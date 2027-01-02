# xunlei-uos —— 迅雷 UOS 版（nixpkgs 同源包 + Linux 托盘菜单补丁）
#
# 上游包基于 Electron 1.8.6：
# - 默认走 GTK2 XEmbed 托盘，菜单样式和分数缩放下的位置与 Plasma 不一致；
# - 提供 GTK2 SONAME 的 libappindicator 后，Electron 会改走 StatusNotifierItem
#   + DBusMenu，由 Plasma 原生渲染菜单；
# - Electron 1.8.6 的 Linux 托盘 right-click 不触发、popUpContextMenu() 为空，
#   因此仍需把 main.js 的菜单改为 Tray.setContextMenu() 并在状态变化时刷新。
# 升级后先确认 minified 片段仍匹配，substituteInPlace 失配会直接构建失败。
{
  lib,
  dpkg,
  stdenv,
  fetchurl,
  buildFHSEnv,
  autoPatchelfHook,
  writeShellScript,
  zenity,
  libappindicator-gtk2,
  nss,
  gtk2,
  alsa-lib,
  dbus-glib,
  libxtst,
  libxdamage,
  libxscrnsaver,
}:

let
  sources = {
    version = "1.0.0.5";
    amd64_url = "https://archive2.kylinos.cn/DEB/KYLIN_DEB/pool/all/com.xunlei.download_1.0.0.5_amd64.deb";
    arm64_url = "https://archive2.kylinos.cn/DEB/KYLIN_DEB/pool/all/com.xunlei.download_1.0.0.5_arm64.deb";
    loongarch64_url = "https://archive2.kylinos.cn/DEB/KYLIN_DEB/pool/all/com.xunlei.download_1.0.0.5_loongarch64.deb";
    amd64_hash = "sha256-7558/p0iyXHdelOvNQvbFqA5kBprv8oJJv178ysoeXg=";
    arm64_hash = "sha256-CciKobahdbub+dGFYy/EY3DSSP6Ge5/bZi/LDuY2MOw=";
    loongarch64_hash = "sha256-X5NIwWaLbajcTJrDUbCwoFICU3gk1kHX3gGvJ/MDYhE=";
  };

  xunlei-unwrapped = stdenv.mkDerivation rec {
    pname = "xunlei-uos";
    version = sources.version;

    src =
      {
        x86_64-linux = fetchurl {
          url = sources.amd64_url;
          hash = sources.amd64_hash;
        };
        aarch64-linux = fetchurl {
          url = sources.arm64_url;
          hash = sources.arm64_hash;
        };
        loongarch64-linux = fetchurl {
          url = sources.loongarch64_url;
          hash = sources.loongarch64_hash;
        };
      }
      .${stdenv.hostPlatform.system}
        or (throw "${pname}-${version}: ${stdenv.hostPlatform.system} is unsupported.");

    buildInputs = [
      nss
      gtk2
      alsa-lib
      dbus-glib
      libxtst
      libxdamage
      libxscrnsaver
    ];

    nativeBuildInputs = [
      dpkg
      autoPatchelfHook
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib
      cp -r opt/apps/com.xunlei.download/files $out/lib/xunlei
      cp -r opt/apps/com.xunlei.download/entries $out/share
      mv $out/share/icons/hicolor/scalable/apps/com.thunder.download.svg \
        $out/share/icons/hicolor/scalable/apps/com.xunlei.download.svg
      substituteInPlace $out/share/applications/com.xunlei.download.desktop \
        --replace-fail "Categories=net" "Categories=Network" \
        --replace-fail "/opt/apps/com.xunlei.download/files/start.sh" "xunlei-uos" \
        --replace-fail "/opt/apps/com.xunlei.download/entries/icons/hicolor/256x256/apps/com.xunlei.download.png" "com.xunlei.download"

      # Electron 1.8.6 的 Linux 托盘只有 setContextMenu() 能弹出菜单。
      # 右键处理改为 setContextMenu；在启动、托盘点按/窗口显示隐藏/配置变更时重建菜单。
      substituteInPlace $out/lib/xunlei/resources/app/out/main.js \
        --replace-fail 'N.popUpContextMenu(a,w.WindowPreferenceNS.getWindowPreference(!0))' 'N.setContextMenu(a)' \
        --replace-fail 'N.setContextMenu(a)})))}function Q(e)' 'N.setContextMenu(a)})));N.on("click",()=>N.emit("right-click"));N.emit("right-click")}function Q(e)' \
        --replace-fail 'I.on("show",()=>{U.silentMainWnd=!1,U.silentSupsWnd=!1})' 'I.on("show",()=>{U.silentMainWnd=!1,U.silentSupsWnd=!1,N&&N.emit("right-click")}),I.on("hide",()=>{N&&N.emit("right-click")}),I.on("minimize",()=>{N&&N.emit("right-click")}),I.on("restore",()=>{N&&N.emit("right-click")})' \
        --replace-fail '2!==Number(i)&&Number(o))}),T.initLiveUD()' '2!==Number(i)&&Number(o)),N&&N.emit("right-click")}),T.initLiveUD()' \
        --replace-fail 'r.ipcMain.on("can-start-all-task",(e,t)=>{R=t})' 'r.ipcMain.on("can-start-all-task",(e,t)=>{R=t,N&&N.emit("right-click")})'

      runHook postInstall
    '';

    meta = {
      description = "Download manager supporting HTTP, FTP, BitTorrent, and eDonkey network protocols";
      homepage = "https://www.xunlei.com";
      license = lib.licenses.unfree;
      maintainers = [ lib.maintainers.linuxwhata ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "loongarch64-linux"
      ];
    };
  };
in
buildFHSEnv {
  inherit (xunlei-unwrapped) pname version meta;
  runScript = writeShellScript "xunlei-launcher" ''
    # 迅雷是纯国内服务，强制直连：Node 侧 request 库会读 http_proxy 等环境变量，
    # Chromium 还会读 KDE 系统代理；清掉环境变量并用 --no-proxy-server 覆盖。
    unset http_proxy https_proxy ftp_proxy all_proxy \
      HTTP_PROXY HTTPS_PROXY FTP_PROXY ALL_PROXY
    export LD_LIBRARY_PATH=${
      lib.makeLibraryPath ([ libappindicator-gtk2 ] ++ libappindicator-gtk2.passthru.runtimeLibs)
    }:$LD_LIBRARY_PATH
    exec ${xunlei-unwrapped}/lib/xunlei/thunder -start $1 "$@" --no-proxy-server
  '';
  extraInstallCommands = ''
    mkdir -p $out
    ln -s ${xunlei-unwrapped}/share $out/share
  '';

  includeClosures = true;
  targetPkgs = _: [
    zenity
    libappindicator-gtk2
  ]; # system tray click events + AppIndicator SNI menu
}
