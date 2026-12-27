# KDE 设备通知器的 MTP 动作改走 GVfs + Bennu
#
# 默认文件管理器是 Bennu（走 GIO/GVfs，不是 KIO 应用），而 kio-extras 的
# solid_mtp.desktop 用 `kioclient5 exec mtp:udi=%i/` 打开 MTP 设备：
#   - KIO 会激活 kmtpd 占用手机 USB 接口，Bennu 走 GVfs 挂载时 gvfsd-mtp
#     报设备忙；
#   - 默认文件管理器不是 KIO 应用时 KIO 用 kioexec 包装，KIO 6.33 的
#     mostLocalUrl 要求协议 Class 为 ":local"，kio-extras 的 mtp worker
#     未声明，kioexec 直接报「格式错误的 URL」。
# 这里在用户级覆盖 ~/.local/share/solid/actions/solid_mtp.desktop，改由脚本
# 用 GVfs 挂载后交给 Bennu 打开。只对启用 Plasma 的主机生效。
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  plasmaEnabled = config.myHome.desktop.enable && osConfig.services.desktopManager.plasma6.enable;
  gio = lib.getBin pkgs.glib;
  systemctl = "${pkgs.systemd}/bin/systemctl";
  bennu = lib.getExe pkgs.bennu;

  bennuOpenMtp = pkgs.writeShellScriptBin "bennu-open-mtp" ''
    set -euo pipefail

    udi="''${1:?missing Solid UDI}"
    sys="''${udi#/org/kde/solid/udev}"
    if [ "$sys" = "$udi" ] || [ ! -d "$sys" ]; then
      echo "bennu-open-mtp: unsupported UDI: $udi" >&2
      exit 1
    fi

    busnum="$(cat "$sys/busnum")"
    devnum="$(cat "$sys/devnum")"
    bus="$(printf '%03d' "$((10#$busnum))")"
    dev="$(printf '%03d' "$((10#$devnum))")"
    uri="mtp://[usb:''${bus},''${dev}]/"
    runtime="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    mountdir="''${runtime}/gvfs/mtp:host=%5Busb%3A''${bus}%2C''${dev}%5D"

    if [ ! -d "$mountdir" ]; then
      if ! ${gio}/bin/gio mount "$uri" >/dev/null 2>&1; then
        # 设备可能仍被 KDE 的 MTP 守护进程（kmtpd）占用，释放后重试
        ${systemctl} --user stop 'dbus-:1.2-org.kde.kmtpd5@*.service' >/dev/null 2>&1 || true
        sleep 1
        ${gio}/bin/gio mount "$uri"
      fi
    fi

    exec ${bennu} "$mountdir"
  '';
in
{
  config = lib.mkIf plasmaEnabled {
    home.packages = [ bennuOpenMtp ];

    xdg.dataFile."solid/actions/solid_mtp.desktop".text = ''
      [Desktop Entry]
      X-KDE-Solid-Predicate=PortableMediaPlayer.supportedProtocols == 'mtp'
      Type=Service
      Actions=open;

      [Desktop Action open]
      Exec=${bennuOpenMtp}/bin/bennu-open-mtp %i
      Icon=system-file-manager
      Name=Browse Files with File Manager
      Name[zh_CN]=用文件管理器浏览文件
    '';
  };
}
