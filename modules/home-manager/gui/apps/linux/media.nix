# 媒体 / 录屏 / 截图
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.myHome.gui.apps.media;
  guiCfg = config.myHome.gui;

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

  # 客户端已有 second-instance 窗口唤回逻辑，但 Linux 版启动时没有获取单实例锁。
  bilibiliSingleInstance = pkgs.bilibili.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.asar ];
    postInstall = (old.postInstall or "") + ''
      asar extract "$out/opt/app.asar" bilibili-app
      substituteInPlace bilibili-app/index.js \
        --replace-fail '"use strict";const electron=require("electron"),' '"use strict";
      {
        const { app } = require("electron");
        if (!app.requestSingleInstanceLock()) {
          app.quit();
          return;
        }
      }
      const electron=require("electron"),'
      asar pack bilibili-app "$out/opt/app.asar"
    '';
  });
in
{
  options.myHome.gui.apps.media.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用媒体和录屏应用";
  };

  config = lib.mkIf (cfg.enable && guiCfg.enable) {
    home.packages = with pkgs; [
      obs-studio
      picgo-wrapped
      picgo-clipboard-upload
      wl-clipboard
      flclash # 代理客户端（nixpkgs 已移除 flclash，本仓库自维护，见 pkgs/flclash/）
      bilibiliSingleInstance
    ];

    # FlClash 由 systemd 用户服务托管，而不是 xdg-autostart：generator 生成的
    # 单元固定 Restart=no，进程一旦退出（niri 重启、core 失联、SIGKILL）代理
    # 就永久消失，只能重启系统（2026-12-05 定位，见 docs/quirks.md）。应用内的
    # 「开机自启」开关（autoLaunch）仍须保持关闭，否则会多拉起一个实例。
    systemd.user.services.flclash = {
      Unit = {
        Description = "FlClash 代理客户端";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        # 连续崩溃时不进入 failed 永久停止，交给 RestartSec 退避重试
        StartLimitIntervalSec = 0;
      };
      Service = {
        ExecStart = "${lib.getExe pkgs.flclash}";
        # 正常退出（用户主动退出）不拉起；崩溃 / SIGKILL / 显示断开才恢复
        Restart = "on-failure";
        RestartSec = 3;
        # FlClash 对 SIGTERM 响应慢，默认 5s 会被 SIGKILL 留下 core/socket
        TimeoutStopSec = "15s";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # GUI 在、但 core 或 7897 端口消失 = 半死状态（日志里的
    # transport_disconnected），看门狗负责重启；用户主动退出时不干预。
    systemd.user.services.flclash-healthcheck = {
      Unit.Description = "FlClash 代理内核健康检查";
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.writeShellScript "flclash-healthcheck" ''
          set -eu
          ${pkgs.procps}/bin/pgrep -x FlClash >/dev/null || exit 0
          if ! ${pkgs.procps}/bin/pgrep -x FlClashCore >/dev/null \
             || [ -z "$(${pkgs.iproute2}/bin/ss -ltnH 'sport = :7897')" ]; then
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

    # bilibili 上游 bug: ~/.config/bilibili/bilibili-flags.conf 中
    # host-resolver-rules 使用了 "http://localhost:3031" 格式，
    # Chromium 不支持带 scheme 前缀的 replacement，导致 DNS 解析失败。
    # 修复: 使用正确格式 "127.0.0.1:3031"
    xdg.configFile."bilibili/bilibili-flags.conf".text = ''
      --host-resolver-rules=MAP bilipc.bilibili.com 127.0.0.1:3031
    '';
  };
}
