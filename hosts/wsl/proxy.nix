# WSL2 代理地址自适应
#
# Windows 侧 FlClash 监听 mySystem.proxy.port，但 WSL2 的网络模式由
# Windows 侧 %USERPROFILE%\.wslconfig 决定，不在本仓库管理范围内：
#   - mirrored 模式：Windows 的 localhost 映射进容器，127.0.0.1 直接可达
#   - NAT 模式（默认）：Windows 宿主位于容器默认网关，127.0.0.1 不可达
# 两种模式下代理地址不同，无法写死。故用定时探测把可达地址写入 envFile：
#   - 探测成功才写文件；失败保留上一次成功的值（首次失败则不创建），
#     并以非零状态退出，systemctl status / journal 能直接看到；
#   - 同名 timer 每分钟重探：FlClash 晚于 WSL 启动、网络模式切换、
#     宿主地址变化都能自愈，而不是只在开机时决定一次。
#
# proxy 模块静态注入的 127.0.0.1 退化为 mirrored 模式的默认值：
# EnvironmentFile 的条目优先级高于 Environment=，探测结果覆盖它。
# 代理地址不可达时 http_proxy 语义是“只用代理且直接失败”，nix 不会回退直连，
# 这会阻断下载或导致转为本地构建，所以 nix-daemon 与 nixos-upgrade 都需要正确地址。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.proxy;
  envFile = "/run/clash-proxy/env";

  # 探测代理地址并写出 systemd EnvironmentFile（KEY=value 格式）。
  # 候选按优先级：mirrored 回环 → NAT 默认网关 → resolv.conf 的 nameserver
  # （部分 NAT 配置里宿主地址只会出现在 DNS 配置中）。
  probeScript = pkgs.writeShellScript "clash-proxy-env" ''
    port=${toString cfg.port}

    # 让 timeout 启动 Bash 后再打开 /dev/tcp，直接复用脚本解释器的绝对路径，
    # 因为服务的 PATH 不包含 bash。
    probe() {
      timeout 1 ${pkgs.runtimeShell} -c "exec 3<>/dev/tcp/$1/$port" 2>/dev/null
    }

    gw=$(ip route show default 2>/dev/null | awk '/^default/ {print $3; exit}')
    ns=
    if [ -r /etc/resolv.conf ]; then
      ns=$(awk '/^nameserver/ {print $2; exit}' /etc/resolv.conf)
    fi

    host=
    seen=" "
    for candidate in 127.0.0.1 "$gw" "$ns"; do
      [ -n "$candidate" ] || continue
      case "$seen" in *" $candidate "*) continue ;; esac
      seen="$seen$candidate "
      if probe "$candidate"; then
        host="$candidate"
        break
      fi
    done

    if [ -z "$host" ]; then
      echo "clash 代理探测失败：''${seen} 的 $port 端口均不可达，保留现有 ${envFile}" >&2
      exit 1
    fi

    old_host=
    if [ -f "${envFile}" ]; then
      while IFS='=' read -r key value; do
        case "$key" in
          http_proxy)
            value=''${value#http://}
            old_host=''${value%%:*}
            break
            ;;
        esac
      done < "${envFile}"
    fi

    install -D -m 644 /dev/stdin "${envFile}" <<EOF
    http_proxy=http://$host:$port
    https_proxy=http://$host:$port
    ftp_proxy=http://$host:$port
    no_proxy=${config.environment.sessionVariables.no_proxy}
    EOF

    if [ "$old_host" != "$host" ]; then
      echo "clash 代理地址：$host:$port（上次：''${old_host:-未写入}）；已在运行的 nix-daemon 与交互 shell 需重启才使用新地址"
    fi
  '';
in
{
  config = lib.mkIf cfg.enable {
    systemd.services.clash-proxy-env = {
      description = "探测 WSL2 宿主代理地址（回环 / 默认网关 / resolv.conf）";
      wantedBy = [ "multi-user.target" ];
      path = [
        pkgs.coreutils
        pkgs.iproute2
        pkgs.gawk
      ];
      serviceConfig = {
        Type = "oneshot";
        # 不设 RemainAfterExit：成功后回到 inactive，定时器触发的 start
        # 才会真正重新执行探测，而不是对 active 单元的空操作。
      };
      script = "exec ${probeScript}";
    };

    systemd.timers.clash-proxy-env = {
      description = "定期重新探测 WSL2 宿主代理地址";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        # 开机后补一次（multi-user.target 已先跑过一次），之后每分钟重探。
        OnBootSec = "1min";
        OnUnitActiveSec = "1min";
        AccuracySec = "5s";
      };
    };

    systemd.services.nix-daemon = {
      after = [ "clash-proxy-env.service" ];
      # 前缀 "-" 容忍文件缺失（探测失败时退回 Environment= 的静态值，
      # 而不是让 nix-daemon 起不来）。EnvironmentFile 只在单元启动时读取：
      # 探测服务改写地址不会通知长期运行的 daemon（脚本会在地址变化时记一条
      # journal，需要时手动 systemctl restart nix-daemon）。
      serviceConfig.EnvironmentFile = "-" + envFile;
    };

    # 定期重建由该服务以 root 身份执行，下载锁定的 flake 输入
    # 走的是客户端进程而非守护进程，需要单独注入代理环境
    systemd.services.nixos-upgrade = {
      after = [ "clash-proxy-env.service" ];
      serviceConfig.EnvironmentFile = "-" + envFile;
    };

    # 交互式 shell：启动时读取探测结果，覆盖 sessionVariables 里的静态 127.0.0.1。
    # 非交互的 root 会话（如 sudo）仍拿静态值，NAT 模式下会显式直连失败；
    # 这是已知未覆盖路径，不代表 NAT 问题已修复（见 docs/quirks.md）。
    home-manager.users.${config.mySystem.primaryUser}.programs.fish.shellInit = ''
      if test -f ${envFile}
        while read -l line
          set -l kv (string split -m1 '=' -- $line)
          if test (count $kv) -eq 2
            set -gx $kv[1] $kv[2]
          end
        end < ${envFile}
      end
    '';
  };
}
