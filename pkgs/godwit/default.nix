# godwit —— AI 原生邮件客户端（上游 godwit-email/godwit）
#
# 为什么自己打包：nixpkgs 未收录；上游只从官网 CDN 发 Linux deb
# （GitHub Releases 没有二进制附件）。
#
# 为什么用 buildFHSEnv：Godwit 是 Go + WebKitGTK 6.0（GTK4）单二进制，WebKit / GTK /
# soup / libsecret / GStreamer 全部在运行时 dlopen，DT_NEEDED 只有 libc，
# 必须给它一套完整的 FHS 运行时。
#
# deb 内置 mygo v1.0.0-beta.13（含 GDK 屏幕 DPI 修复），无需再叠 LD_PRELOAD。
# 升级时可用 `go version -m opt/godwit/godwit` 确认内嵌版本。
#
# 升级步骤：
#   1. curl -sIL https://godwit.email/download/linux-amd64 看重定向到哪个版本；
#   2. nix store prefetch-file --json --hash-type sha256 \
#        https://dl.godwit.email/godwit_<版本>_amd64.deb
{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  buildFHSEnv,
  writeShellScriptBin,
  writeShellScript,
  gtk4,
  gtk4-layer-shell,
  webkitgtk_6_0,
  glib,
  libsoup_3,
  libsecret,
  alsa-lib,
  libayatana-appindicator,
  librsvg,
  gst_all_1,
  libgpg-error,
  libgcrypt,
  openssl,
  nss,
  nspr,
  expat,
  libxkbcommon,
  libdrm,
  mesa,
  libGL,
  libx11,
  libxcomposite,
  libxdamage,
  libxrandr,
  libxfixes,
  libxcb,
  libxext,
  libxcursor,
  libxi,
  libxtst,
  libxrender,
  dbus,
  at-spi2-atk,
  at-spi2-core,
  cups,
  pango,
  cairo,
  gdk-pixbuf,
  zlib,
  fontconfig,
  freetype,
  libpng,
  libjpeg,
  wayland,
}@deps:
let
  version = "1.47.0";

  src = fetchurl {
    url = "https://dl.godwit.email/godwit_${version}_amd64.deb";
    hash = "sha256-iAlh8ykazSj8jPdaUuyjswQEyyjSV3wFicF4Myfd84o=";
  };

  meta = {
    description = "AI-native email client";
    homepage = "https://godwit.email";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
  };

  app = (import ../lib).mkDebPayload deps {
    pname = "godwit";
    inherit version src meta;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/opt/godwit
      cp -a opt/godwit/. $out/opt/godwit/
      mkdir -p $out/share
      cp -a usr/share/icons $out/share/ 2>/dev/null || true
      cp -a usr/share/pixmaps $out/share/ 2>/dev/null || true
      runHook postInstall
    '';

  };

  runtimePkgs =
    pkgs: with pkgs; [
      webkitgtk_6_0
      gtk4
      gtk4-layer-shell
      glib
      libsoup_3
      libsecret
      alsa-lib
      libayatana-appindicator
      librsvg
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-libav
      gst_all_1.gst-plugins-ugly
      libgpg-error
      libgcrypt
      openssl
      nss
      nspr
      expat
      libxkbcommon
      libdrm
      mesa
      libGL
      libx11
      libxcomposite
      libxdamage
      libxrandr
      libxfixes
      libxcb
      libxext
      libxcursor
      libxi
      libxtst
      libxrender
      dbus
      at-spi2-atk
      at-spi2-core
      cups
      pango
      cairo
      gdk-pixbuf
      zlib
      fontconfig
      freetype
      libpng
      libjpeg
      wayland
    ];

  fhs = buildFHSEnv {
    name = "godwit-fhs";

    targetPkgs = runtimePkgs;

    runScript = writeShellScript "godwit-run" ''
      exec ${app}/opt/godwit/godwit "$@"
    '';
  };

  launcher = writeShellScriptBin "godwit" ''
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    if [ -z "''${WAYLAND_DISPLAY:-}" ] && [ -z "''${DISPLAY:-}" ]; then
      [ -S "$XDG_RUNTIME_DIR/wayland-1" ] && export WAYLAND_DISPLAY=wayland-1
      export DISPLAY="''${DISPLAY:-:0}"
    fi

    [ -n "''${WAYLAND_DISPLAY:-}" ] && export GDK_BACKEND="''${GDK_BACKEND:-wayland,x11}"
    export WEBKIT_DISABLE_DMABUF_RENDERER=1
    export WEBKIT_DISABLE_COMPOSITING_MODE=1
    export GIO_USE_VFS=local
    export GIO_MODULE_DIR="''${GIO_MODULE_DIR:-/nonexistent}"

    exec ${fhs}/bin/godwit-fhs "$@"
  '';
in
stdenvNoCC.mkDerivation {
  pname = "godwit";
  inherit version;

  dontUnpack = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 ${launcher}/bin/godwit $out/bin/godwit
    cp -a ${app}/share $out/share
    chmod -R u+w $out/share

    mkdir -p $out/share/applications
    cat > $out/share/applications/godwit.desktop <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=Godwit
    GenericName=Mail Client
    Comment=AI-native email client
    Exec=godwit %U
    TryExec=godwit
    Icon=godwit
    Terminal=false
    Categories=Network;Email;
    MimeType=x-scheme-handler/mailto;
    StartupWMClass=godwit
    EOF

    runHook postInstall
  '';

  meta = meta // {
    mainProgram = "godwit";
  };
}
