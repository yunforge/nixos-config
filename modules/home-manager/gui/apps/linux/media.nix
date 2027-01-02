# 媒体 / 录屏 / 截图
{
  lib,
  myLib,
  config,
  osConfig,
  pkgs,
  ...
}:
let

  picgo-clipboard-upload = pkgs.writeShellScriptBin "picgo-clipboard-upload" ''
    set -euo pipefail
    TMPFILE=$(mktemp -t picgo-upload.XXXXXX.png)
    trap 'rm -f "$TMPFILE"' EXIT
    if ! ${pkgs.wl-clipboard}/bin/wl-paste --type image/png > "$TMPFILE" 2>/dev/null; then
      ${pkgs.libnotify}/bin/notify-send -u critical \
        -i dialog-error \
        "PicGo 上传失败" "剪贴板中没有图片"
      exit 1
    fi
    if [ ! -s "$TMPFILE" ]; then
      ${pkgs.libnotify}/bin/notify-send -u critical \
        -i dialog-error \
        "PicGo 上传失败" "剪贴板图片为空"
      exit 1
    fi
    RESPONSE=$(${pkgs.curl}/bin/curl -s -X POST http://127.0.0.1:36677/upload \
      -H "Content-Type: application/json" \
      -d "{\"list\":[\"$TMPFILE\"]}" 2>/dev/null || echo "")
    URL=$(echo "$RESPONSE" | ${pkgs.jq}/bin/jq -r \
      '.result[0] // .data[0] // .result // .data // empty' 2>/dev/null || echo "")
    if [ -n "$URL" ] && [ "$URL" != "null" ]; then
      echo -n "$URL" | ${pkgs.wl-clipboard}/bin/wl-copy
      ${pkgs.libnotify}/bin/notify-send \
        -i picgo \
        "PicGo 上传成功" "URL 已复制到剪贴板"
    else
      ERR_MSG=$(echo "$RESPONSE" | ${pkgs.jq}/bin/jq -r \
        '.message // .error // "Server 未响应"' 2>/dev/null || echo "$RESPONSE")
      ${pkgs.libnotify}/bin/notify-send -u critical \
        -i dialog-error \
        "PicGo 上传失败" "请确认 PicGo 已启动且 Server 已开启（端口 36677）"
      exit 1
    fi
  '';

  picgo-wrapped = pkgs.symlinkJoin {
    name = "picgo-wrapped";
    paths = [ pkgs.picgo ];
    buildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/picgo \
        --set ELECTRON_OZONE_PLATFORM_HINT wayland \
        --set NIXOS_OZONE_WL 1 \
        --prefix PATH : ${pkgs.wl-clipboard}/bin
    '';
  };

  # FlClash 的数据目录（~/.local/share/com.follow.clash）是应用运行时状态，
  # 无法由 HM 直接管理；这里幂等地写入国内直连覆写脚本（flclash/cn-direct.js）、
  # 在 database.sqlite 里绑定到订阅，并开启 geo-auto-update。见 docs/quirks.md。
  flclash-seed = pkgs.writeShellScript "flclash-seed" ''
    exec ${pkgs.python3}/bin/python3 -I ${./flclash/seed.py} \
      --script ${./flclash/cn-direct.js}
  '';
in
myLib.guiAppModule config "media" "启用媒体和录屏应用" {
  home.packages = with pkgs; [
    obs-studio
    picgo-wrapped
    picgo-clipboard-upload
    wl-clipboard
    flclash # 代理客户端（nixpkgs 已移除 flclash，本仓库自维护，见 pkgs/flclash/）
    giligili # B 站桌面客户端（GPUI，自维护包见 pkgs/giligili）
  ];

  # FlClash 运行中直接改它的 sqlite / 偏好文件会被应用内存里的状态盖回去，
  # 故只在应用未运行时执行；应用运行中则等下次重启服务由 ExecStartPre 完成。
  home.activation.flclashSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if ${pkgs.procps}/bin/pgrep -x FlClash >/dev/null; then
      echo "FlClash 正在运行，跳过覆写脚本注入；重启 flclash.service 后生效" >&2
    else
      $DRY_RUN_CMD ${flclash-seed}
    fi
  '';

  # FlClash 由 systemd 用户服务托管，而不是 xdg-autostart：generator 生成的
  # 单元固定 Restart=no，进程退出后代理不会恢复。应用内「开机自启」保持关闭，
  # 否则会多拉起一个实例。见 docs/quirks.md。
  systemd.user.services.flclash = {
    Unit = {
      Description = "FlClash 代理客户端";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
      # 连续崩溃时不进入 failed 永久停止，交给 RestartSec 退避重试
      StartLimitIntervalSec = 0;
    };
    Service = {
      # 启动前注入覆写脚本与 Geo 自动更新：幂等，FlClash 运行中不会改数据
      ExecStartPre = "${flclash-seed}";
      ExecStart = "${lib.getExe pkgs.flclash}";
      # 正常退出（用户主动退出）不拉起；崩溃 / SIGKILL / 显示断开才恢复
      Restart = "on-failure";
      RestartSec = 3;
      # FlClash 对 SIGTERM 响应慢，默认 5s 会被 SIGKILL 留下 core/socket
      TimeoutStopSec = "15s";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # GUI 在、但 core 缺失或代理端口不可达 = 半死状态（日志里的
  # transport_disconnected），看门狗负责重启；用户主动退出时不干预。
  systemd.user.services.flclash-healthcheck = {
    Unit.Description = "FlClash 代理内核健康检查";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.writeShellScript "flclash-healthcheck" ''
        set -eu
        ${pkgs.procps}/bin/pgrep -x FlClash >/dev/null || exit 0
        if ! ${pkgs.procps}/bin/pgrep -x FlClashCore >/dev/null \
           || ! ${pkgs.coreutils}/bin/timeout 2 ${pkgs.runtimeShell} -c "exec 3<>/dev/tcp/127.0.0.1/${toString osConfig.mySystem.proxy.port}" 2>/dev/null; then
          ${pkgs.systemd}/bin/systemctl --user restart flclash.service
        fi
      ''}";
    };
  };

  systemd.user.timers.flclash-healthcheck = {
    Unit.Description = "每 30 秒检查 FlClash 代理端口";
    Timer = {
      OnBootSec = "2min";
      OnUnitActiveSec = "30s";
      Unit = "flclash-healthcheck.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
