# 把主机 HTTP 代理转发给 libvirt NAT 网段里的客户机
#
# mihomo（FlClash）默认只监听 127.0.0.1（allow-lan: false），而 libvirt 默认
# NAT 网络的网关就是宿主机（192.168.122.1）。本模块提供两种互不冲突的方式：
#
#   - exposeToVms：在网桥地址上 socat 转发到回环端口，客户机手动把系统代理
#     指向 192.168.122.1:<port>（Windows 见 docs/winapps.md「客户机上网」）；
#   - transparentForVms：在 virbr0 上做 iptables 重定向 + redsocks，客户机
#     零配置，所有 TCP 自动经 mihomo；DNS 劫持到 mihomo 的 fake-ip DNS，
#     UDP/QUIC 丢弃迫使应用回落 TCP。
#
# 两条常见出路都不可取：① 在 FlClash 里开「允许局域网连接」——mihomo 改绑
# 0.0.0.0，代理顺带对整个局域网开放，且该开关是 GUI 状态（不归 Nix 管）；
# ② 仿 Docker 用 nftables DNAT 到 127.0.0.1——需要打开
# net.ipv4.conf.all.route_localnet，等于允许把回环地址当可路由地址，且对**所有**
# 接口生效，收窄了内核的默认安全假设。
#
# 故 exposeToVms 在网桥地址上做一次显式 TCP 转发（监听范围仅限 virbr0，不触碰
# 全局 sysctl）；transparentForVms 用 REDIRECT 把目的地址改写成 virbr0 的地址，
# redsocks 只监听该地址，同样不需要 route_localnet，也不依赖 Clash 侧的 GUI 开关。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.proxy;
  transparentProxyEnabled = cfg.enable && cfg.transparentForVms;

  # libvirt 默认网络（network 'default'，autostart = yes）的网桥。本仓库未自定义
  # libvirt 网络，故沿用默认名；若日后改了网桥名，此处需同步（转发与 redsocks
  # 共用这一常量，网桥地址则在各自启动时运行时解析）。
  bridge = "virbr0";

  # 重试间隔：virbr0 未就绪时按此周期重启（libvirtd 为 socket 激活，网桥随
  # libvirtd/默认网络启动才出现，开机瞬间未必存在）
  retrySec = 2;
  # 网桥长期未出现时要能一直等下去，不能被 systemd 的启动频率限制卡在 failed
  bridgeRetry = {
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig = {
      Restart = "always";
      RestartSec = retrySec;
    };
  };

  # redsocks 在网桥地址上的监听端口（仅客户机可达，与 mihomo 的 7897 分开）
  redsocksPort = 12345;

  proxyJump = "PREROUTING -i ${bridge} -j LIBVIRT_PROXY";
  quicDrop = "-i ${bridge} -p udp --dport 443 -j DROP";

  # redsocks 配置模板：local_ip 必须是网桥当前地址，而声明式配置在构建期求值、
  # 拿不到运行时地址，故先写占位符，由启动脚本解析网桥地址后替换。
  redsocksConfTemplate = pkgs.writeText "redsocks.conf.in" ''
    base {
      log_debug = off;
      log_info = off;
      log = stderr;

      daemon = off;
      redirector = iptables;

      user = redsocks;
      group = redsocks;
    }

    redsocks {
      local_ip = @BRIDGE_ADDR@;
      local_port = ${toString redsocksPort};

      ip = 127.0.0.1;
      port = ${toString cfg.port};
      type = socks5;

      disclose_src = false;
    }
  '';
in
{
  options.mySystem.proxy.exposeToVms = lib.mkEnableOption "把主机代理转发到 libvirt 网桥（供客户机手动配置代理）";

  options.mySystem.proxy.transparentForVms = lib.mkEnableOption "把 libvirt 客户机的 TCP 与 DNS 透明转发到主机代理（客户机零配置）";

  config = {
    # 误用防护：开转发而 virtualization 未开时 virbr0 永不出现，转发服务只能靠
    # Restart 轮询无限空转，故在构建期用 assertion 拦下
    assertions = [
      {
        assertion = cfg.exposeToVms -> config.mySystem.virtualization.enable;
        message = ''
          mySystem.proxy.exposeToVms 已开启，但 mySystem.virtualization.enable 未开启：
          libvirt 默认网桥 virbr0 不会存在，libvirt-proxy-forward 只能无限重试。
          先开虚拟化，或关掉 exposeToVms。
        '';
      }
      {
        # 服务本身由 mkIf (cfg.enable && cfg.exposeToVms) 门控：只开 exposeToVms
        # 会被静默跳过，客户机拿不到转发且无构建期报错，故同样在构建期拦下
        assertion = cfg.exposeToVms -> cfg.enable;
        message = ''
          mySystem.proxy.exposeToVms 已开启，但 mySystem.proxy.enable 未开启：
          没有可用的上游代理端口，libvirt-proxy-forward 会被跳过，客户机拿不到转发。
          先开代理，或关掉 exposeToVms。
        '';
      }
      {
        assertion = cfg.transparentForVms -> config.mySystem.virtualization.enable;
        message = ''
          mySystem.proxy.transparentForVms 已开启，但 mySystem.virtualization.enable 未开启：
          libvirt 默认网桥 virbr0 不会存在，透明代理规则永远不会命中。
          先开虚拟化，或关掉 transparentForVms。
        '';
      }
      {
        assertion = cfg.transparentForVms -> cfg.enable;
        message = ''
          mySystem.proxy.transparentForVms 已开启，但 mySystem.proxy.enable 未开启：
          没有可用的上游代理端口。先开代理，或关掉 transparentForVms。
        '';
      }
    ];

    systemd.services.libvirt-proxy-forward = lib.mkIf (cfg.enable && cfg.exposeToVms) (
      bridgeRetry
      // {
        description = "把主机代理（FlClash）转发到 libvirt 网桥";

        # 不声明 libvirtd 依赖：libvirtd 是 socket 激活的，virbr0 何时出现不由本单元
        # 掌控，靠 Restart 轮询等待更可靠（每次重试都在日志里写明原因）。
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        serviceConfig = bridgeRetry.serviceConfig // {
          Type = "simple";
        };

        path = [
          pkgs.iproute2
          pkgs.gawk
          pkgs.coreutils
        ];

        script = ''
          port=${toString cfg.port}
          bridge=${bridge}
          target=127.0.0.1

          # 解析网桥当前的 IPv4 地址（即客户机看到的网关），不写死 192.168.122.1：
          # 网段由 libvirt 网络定义决定，改了定义这里应跟着走
          addr=$(ip -4 -o addr show dev "$bridge" 2>/dev/null | awk '{ split($4, a, "/"); print a[1]; exit }')
          if [ -z "$addr" ]; then
            echo "$(date '+%F %T') libvirt-proxy-forward: 网桥 $bridge 无 IPv4 地址（libvirt 默认网络未就绪），${toString retrySec}s 后重试" >&2
            exit 1
          fi

          echo "$(date '+%F %T') libvirt-proxy-forward: $bridge $addr:$port -> $target:$port（监听仅限本网桥）"
          # fork：每个客户机连接一个子进程；TCP 直通，HTTP CONNECT 等语义由客户机与代理自行协商
          exec ${pkgs.socat}/bin/socat "TCP-LISTEN:$port,bind=$addr,fork,reuseaddr" "TCP:$target:$port"
        '';
      }
    );

    # 透明模式的后端：redsocks 接收被 REDIRECT 进来的客户机 TCP，再用 SOCKS5
    # 转给 mihomo 的 mixed 端口。只监听网桥地址，不暴露给局域网。
    #
    # 用 socks5 而不是 http-connect：redsocks 0.5 判断 libevent 版本用的是
    # _EVENT_NUMERIC_VERSION，而 libevent 2.1 已改名，于是编译时落到旧接口
    # evbuffer_readline（EOL_ANY）——该接口会把响应头末尾的 "\r\n\r\n" 当一段连续
    # 换行吞掉，http-connect 状态机永远等不到空行、不进入 relay，客户机表现为
    # 「连上了但没有响应」。详见 docs/quirks.md。
    services.redsocks = lib.mkIf transparentProxyEnabled {
      enable = true;
      # 只借用上游模块创建的用户/组；配置与启动命令由下方单元在运行时生成
      # （local_ip 要取网桥地址，构建期无法得知），故留空避免多生成一份静态
      # 配置，也不会挂上游的 OUTPUT 劫持规则（virbr0 的规则由本模块管理）。
      redsocks = [ ];
    };

    # redsocks 监听网桥地址，而该地址只有运行时才知道（且随 libvirt 网络定义
    # 变化）。故覆盖上游固定的启动命令：解析地址、替换模板后再启动；网桥未就绪
    # 时退出，由 Restart 重试（libvirtd 是 socket 激活的，开机时地址可能未出现）。
    systemd.services.redsocks = lib.mkIf transparentProxyEnabled (
      bridgeRetry
      // {
        script = lib.mkForce ''
          bridge=${bridge}
          port=${toString redsocksPort}
          proxy=127.0.0.1:${toString cfg.port}

          # 与 libvirt-proxy-forward 同一套解析逻辑：网桥当前的 IPv4 地址既是
          # 客户机看到的网关，也是 REDIRECT 改写后的目标地址。
          addr=$(ip -4 -o addr show dev "$bridge" 2>/dev/null | awk '{ split($4, a, "/"); print a[1]; exit }')
          if [ -z "$addr" ]; then
            echo "$(date '+%F %T') redsocks: 网桥 $bridge 无 IPv4 地址（libvirt 默认网络未就绪），${toString retrySec}s 后重试" >&2
            exit 1
          fi

          sed "s/@BRIDGE_ADDR@/$addr/" ${redsocksConfTemplate} > /run/redsocks/redsocks.conf
          echo "$(date '+%F %T') redsocks: 监听 $addr:$port -> $proxy（仅本网桥）"
          exec ${pkgs.redsocks}/bin/redsocks -c /run/redsocks/redsocks.conf
        '';
        path = [
          pkgs.iproute2
          pkgs.gawk
          pkgs.coreutils
          pkgs.gnused
        ];
        serviceConfig = bridgeRetry.serviceConfig // {
          Type = "simple";
          RuntimeDirectory = "redsocks";
        };
      }
    );

    # 透明转发规则只在防火墙脚本里维护，不引入 nftables 后端切换。REDIRECT 在
    # PREROUTING 中把目的地址改写成入接口（virbr0）的地址，故 redsocks 监听
    # 网桥地址即可，无需 route_localnet。
    networking.firewall.extraCommands = lib.mkIf transparentProxyEnabled ''
      # 客户机 -> 外网的 TCP 与 DNS 改投宿主代理；只匹配从 virbr0 进入的
      # 转发流量，不影响宿主自身与局域网。
      # 先清掉可能残留的跳转/丢弃规则（extraStopCommands 正常也会做，
      # 这里兜底 ExecStart 被单独重跑的异常路径），其余规则一次性重建。
      iptables -w -t nat -D ${proxyJump} 2>/dev/null || true
      iptables -w -D FORWARD ${quicDrop} 2>/dev/null || true

      iptables-restore -w --noflush <<'EOF'
      *nat
      :LIBVIRT_PROXY - [0:0]
      -F LIBVIRT_PROXY

      # DNS 放在私网放行之前：客户机的默认 DNS 就是网桥地址，也必须改投
      # mihomo 的 fake-ip DNS，否则 mihomo 只能看到 IP、拿不到域名。
      -A LIBVIRT_PROXY -p udp --dport 53 -j REDIRECT --to-ports ${toString cfg.dnsPort}
      -A LIBVIRT_PROXY -p tcp --dport 53 -j REDIRECT --to-ports ${toString cfg.dnsPort}

      # 私网/保留地址直连：含宿主服务、其他 VM、exposeToVms 的 socat 转发口。
      # 注意不要排除 198.18.0.0/16 —— 那是 mihomo fake-ip 的地址段，必须
      # 送进 redsocks 才能映射回域名。
      -A LIBVIRT_PROXY -d 0.0.0.0/8 -j RETURN
      -A LIBVIRT_PROXY -d 10.0.0.0/8 -j RETURN
      -A LIBVIRT_PROXY -d 127.0.0.0/8 -j RETURN
      -A LIBVIRT_PROXY -d 169.254.0.0/16 -j RETURN
      -A LIBVIRT_PROXY -d 172.16.0.0/12 -j RETURN
      -A LIBVIRT_PROXY -d 192.168.0.0/16 -j RETURN
      -A LIBVIRT_PROXY -d 224.0.0.0/4 -j RETURN
      -A LIBVIRT_PROXY -d 240.0.0.0/4 -j RETURN

      # 其余 TCP 全部交给 redsocks（SOCKS5 可承载任意 TCP）
      -A LIBVIRT_PROXY -p tcp -j REDIRECT --to-ports ${toString redsocksPort}

      -A ${proxyJump}
      COMMIT

      *filter
      # QUIC 走 UDP，redsocks 无法转发；丢弃 UDP/443 迫使浏览器回落 TCP。
      # 其余 UDP（游戏、语音等）不在本方案的覆盖范围内，仍直连。
      -I FORWARD 1 ${quicDrop}
      COMMIT
      EOF
    '';

    networking.firewall.extraStopCommands = lib.mkIf transparentProxyEnabled ''
      iptables -w -t nat -D ${proxyJump} 2>/dev/null || true
      iptables -w -t nat -F LIBVIRT_PROXY 2>/dev/null || true
      iptables -w -t nat -X LIBVIRT_PROXY 2>/dev/null || true
      iptables -w -D FORWARD ${quicDrop} 2>/dev/null || true
    '';
  };
}
