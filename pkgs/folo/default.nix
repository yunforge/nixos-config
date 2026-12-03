# folo —— AI RSS 阅读器（上游 RSSNext/Folo）
#
# 为什么自己打包：2026-12-03 起从 ~/Apps 迁入本仓库统一维护。nixpkgs 虽已收录
# folo，但这里直接跟上游官方 release deb，版本与上游发布对齐、不受 nixpkgs 更新
# 节奏影响。
#
# 为什么用 buildFHSEnv：Electron 的 deb 声明了 gtk3 / nss / atspi / gbm /
# xcb-dri3 / notify / drm / xdg-utils，运行时还会 dlopen libsecret、pulse、
# libva/mesa/vulkan 与整套 X/Wayland 栈。FHS 环境比逐一手工 patchelf 稳。
#
# 沙箱：deb 里的 chrome-sandbox 在用户目录下无法 SUID；本机内核允许非特权
# user namespace，Chromium 自动使用 namespace 沙箱，无需 --no-sandbox。
#
# 升级步骤：
#   1. 从 GitHub release 的 desktop/v<版本> 取 Folo-<版本>-linux-x64.deb；
#   2. 用 GitHub API 的 asset digest（sha256:<hex>）核对，转 SRI：
#      nix hash convert --hash-algo sha256 --to sri <hex>
{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  buildFHSEnv,
  writeShellScriptBin,
  writeShellScript,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  harfbuzz,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxshmfence,
  mesa,
  nspr,
  nss,
  pango,
  systemd,
  udev,
  vulkan-loader,
  wayland,
  xdg-utils,
}:
let
  version = "1.18.0";

  src = fetchurl {
    url = "https://github.com/RSSNext/Folo/releases/download/desktop/v${version}/Folo-${version}-linux-x64.deb";
    hash = "sha256-/zFx2FF2ijeZuFaCTRjs4fIUxvOJk58T7y7LieAaaEs=";
  };

  app = stdenvNoCC.mkDerivation {
    pname = "folo-unwrapped";
    inherit version src;

    nativeBuildInputs = [ dpkg ];

    unpackPhase = ''
      runHook preUnpack
      # dpkg-deb -x 会尝试恢复 setuid（chrome-sandbox 是 rwsr-xr-x），
      # 在构建沙箱里必失败；走 fsys-tarfile 并让 tar 忽略同权限位。
      dpkg-deb --fsys-tarfile $src | tar -x --no-same-permissions
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/usr/lib
      cp -a usr/lib/folo $out/usr/lib/
      mkdir -p $out/share
      cp -a usr/share/icons $out/share/ 2>/dev/null || true
      cp -a usr/share/pixmaps $out/share/ 2>/dev/null || true
      runHook postInstall
    '';

    meta = {
      description = "AI-powered RSS reader";
      homepage = "https://github.com/RSSNext/Folo";
      license = lib.licenses.agpl3Only;
      platforms = [ "x86_64-linux" ];
    };
  };

  fhs = buildFHSEnv {
    name = "folo-fhs";

    targetPkgs =
      pkgs: with pkgs; [
        alsa-lib
        at-spi2-atk
        at-spi2-core
        atk
        cairo
        cups
        dbus
        expat
        fontconfig
        freetype
        gdk-pixbuf
        glib
        gtk3
        harfbuzz
        libdrm
        libgbm
        libGL
        libnotify
        libpulseaudio
        libsecret
        libva
        libx11
        libxcb
        libxcomposite
        libxcursor
        libxdamage
        libxext
        libxfixes
        libxi
        libxkbcommon
        libxrandr
        libxscrnsaver
        libxshmfence
        mesa
        nspr
        nss
        pango
        systemd
        udev
        vulkan-loader
        wayland
        xdg-utils
      ];

    runScript = writeShellScript "folo-run" ''
      exec ${app}/usr/lib/folo/Folo "$@"
    '';
  };

  launcher = writeShellScriptBin "folo" ''
    # Electron 从导出 ELECTRON_RUN_AS_NODE 的 agent shell 启动时会退化成 Node，
    # 窗口不出现；清掉它。
    unset ELECTRON_RUN_AS_NODE
    if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
      exec ${fhs}/bin/folo-fhs --ozone-platform="''${FOLO_OZONE:-wayland}" "$@"
    fi
    exec ${fhs}/bin/folo-fhs "$@"
  '';
in
stdenvNoCC.mkDerivation {
  pname = "folo";
  inherit version;

  dontUnpack = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 ${launcher}/bin/folo $out/bin/folo
    cp -a ${app}/share $out/share
    chmod -R u+w $out/share

    # deb 只把图标放在 share/pixmaps；补一份 hicolor，桌面按名字查找更可靠。
    install -Dm644 ${app}/share/pixmaps/folo.png \
      $out/share/icons/hicolor/512x512/apps/folo.png

    # deb 自带的桌面项指向 /usr/lib/folo/Folo；改走包装器，并保留图标。
    mkdir -p $out/share/applications
    cat > $out/share/applications/folo.desktop <<'EOF'
    [Desktop Entry]
    Name=Folo
    Comment=AI-powered RSS reader
    Exec=folo %U
    TryExec=folo
    Icon=folo
    Terminal=false
    Type=Application
    Categories=Network;News;
    StartupWMClass=folo
    EOF

    runHook postInstall
  '';

  meta = with lib; {
    description = "AI-powered RSS reader";
    homepage = "https://github.com/RSSNext/Folo";
    license = licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "folo";
  };
}
