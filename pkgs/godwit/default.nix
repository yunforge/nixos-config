# godwit —— AI 原生邮件客户端（上游 godwit-email/godwit）
#
# 为什么自己打包：nixpkgs 未收录；上游只从官网 CDN 发 Linux deb
# （GitHub Releases 没有二进制附件）。
#
# 为什么用 buildFHSEnv：Godwit 是 Go + WebKitGTK 4.1 单二进制，WebKit / GTK /
# soup / libsecret / GStreamer 全部在运行时 dlopen，DT_NEEDED 只有 libc，
# 必须给它一套完整的 FHS 运行时。
#
# ⚠️ 正文空白修复：Godwit 1.43.0 的 go.mod 仍锁 mygo v0.10.0，而 GDK 在 NixOS
# 下可能报告非法屏幕 DPI（0/1/2），WebKitGTK 据此算出负的 deviceScaleFactor，
# 邮件正文页从不布局。mygo v0.11.0 已修复但尚未进入 Godwit 发布版。这里用
# LD_PRELOAD 把 gdk_screen_get_resolution() 固定为 96：mygo 与 WebKitGTK 拿到的
# 都是正常值，效果等同升级 mygo，且升级 Godwit 只需改 deb 版本与哈希。
# 上游修复进入 Godwit 后可以删除这个 shim（见 docs/quirks.md）。
#
# ⚠️ 窗口首次 configure 可能拿到非法尺寸，mygo 的 WebKit surface 画不出来，
# 表现为整窗黑或刚启动就打开邮件时正文空白。包装器会在窗口出现后通过
# niri / KWin 触发一次尺寸变化，强制重新 configure（原 ~/Apps 脚本的同一套兜底）。
#
# 升级步骤：
#   1. curl -sIL https://godwit.email/download/linux-amd64 看重定向到哪个版本；
#   2. nix store prefetch-file --json --hash-type sha256 \
#        https://dl.godwit.email/godwit_<版本>_amd64.deb
{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  dpkg,
  buildFHSEnv,
  writeShellScriptBin,
  writeShellScript,
  writeText,
  python3,
  webkitgtk_4_1,
  gtk3,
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
}:
let
  version = "1.43.0";

  src = fetchurl {
    url = "https://dl.godwit.email/godwit_${version}_amd64.deb";
    hash = "sha256-89lnd4/8J9dxPAFc/+K71MqXn8KKKMnKTjikLO5fhsY=";
  };

  app = stdenvNoCC.mkDerivation {
    pname = "godwit-unwrapped";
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
      mkdir -p $out/opt/godwit
      cp -a opt/godwit/. $out/opt/godwit/
      mkdir -p $out/share
      cp -a usr/share/icons $out/share/ 2>/dev/null || true
      cp -a usr/share/pixmaps $out/share/ 2>/dev/null || true
      runHook postInstall
    '';

    meta = {
      description = "AI-native email client";
      homepage = "https://godwit.email";
      license = lib.licenses.agpl3Only;
      platforms = [ "x86_64-linux" ];
    };
  };

  # 把 GDK 分辨率固定为 96，等价于 mygo v0.11 的修复，无需重编译 Godwit。
  resolutionShim = stdenv.mkDerivation {
    pname = "godwit-gdk-res-shim";
    version = "1";
    dontUnpack = true;
    buildPhase = ''
      runHook preBuild
      $CC -shared -fPIC -O2 -o gdk-res-shim.so ${./gdk-res-shim.c}
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 gdk-res-shim.so $out/lib/gdk-res-shim.so
      runHook postInstall
    '';
  };

  runtimePkgs =
    pkgs: with pkgs; [
      webkitgtk_4_1
      gtk3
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
      xorg.libX11
      xorg.libXcomposite
      xorg.libXdamage
      xorg.libXrandr
      xorg.libXfixes
      xorg.libxcb
      xorg.libXext
      xorg.libXcursor
      xorg.libXi
      xorg.libXtst
      xorg.libXrender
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

    # $out/usr/lib 是 usrmerge 的软链（指向 /usr/lib），不能往下 mkdir；
    # 放到 usr/share（真实目录）里。
    extraBuildCommands = ''
      mkdir -p $out/usr/share/godwit
      cp ${resolutionShim}/lib/gdk-res-shim.so $out/usr/share/godwit/
    '';

    runScript = writeShellScript "godwit-run" ''
      export LD_PRELOAD="/usr/share/godwit/gdk-res-shim.so''${LD_PRELOAD:+:$LD_PRELOAD}"
      exec ${app}/opt/godwit/godwit "$@"
    '';
  };

  # 窗口出现后给合成器一次 configure，让 mygo 用合法尺寸重建 WebKit surface。
  nudge = writeShellScriptBin "godwit-nudge" ''
        set -u

        cache="''${XDG_CACHE_HOME:-$HOME/.cache}"
        mkdir -p "$cache" 2>/dev/null || exit 0

        kwin_nudge() {
          local delta="$1" qdbus_bin sid t V
          qdbus_bin="$(command -v qdbus 2>/dev/null || command -v qdbus6 2>/dev/null || true)"
          [ -z "$qdbus_bin" ] && return 1
          cat > "$cache/.godwit-nudge.js" <<EOF
    var wins = workspace.windowList();
    for (var i = 0; i < wins.length; i++) {
        var w = wins[i];
        if (String(w.resourceClass).toLowerCase() === "godwit") {
            var g = w.frameGeometry;
            w.frameGeometry = { x: g.x, y: g.y, width: g.width, height: g.height + ($delta) };
            break;
        }
    }
    EOF
          sid="$("$qdbus_bin" org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
              "$cache/.godwit-nudge.js" "godwit-nudge-$$-$delta" 2>/dev/null)"
          [ -n "$sid" ] || return 1
          for t in $(seq 1 20); do
            V="$("$qdbus_bin" org.kde.KWin "/Scripting/Script$sid" 2>/dev/null)"
            if [ -n "$V" ] && ! printf '%s' "$V" | grep -q '^Error'; then
              "$qdbus_bin" org.kde.KWin "/Scripting/Script$sid" org.kde.kwin.Script.run >/dev/null 2>&1
              "$qdbus_bin" org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript \
                  "godwit-nudge-$$-$delta" >/dev/null 2>&1
              return 0
            fi
            sleep 0.3
          done
          "$qdbus_bin" org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript \
              "godwit-nudge-$$-$delta" >/dev/null 2>&1
          return 1
        }

        if [ -n "''${NIRI_SOCKET:-}" ]; then
          niri_bin="$(command -v niri 2>/dev/null || true)"
          py="$(command -v python3 2>/dev/null || true)"
          if [ -n "$niri_bin" ] && [ -n "$py" ]; then
            for i in $(seq 1 30); do
              sleep 1
              wid=$("$niri_bin" msg --json windows 2>/dev/null | "$py" -c '
    import sys, json
    for w in json.load(sys.stdin):
        if w.get("app_id") == "godwit":
            print(w["id"]); break
    ' 2>/dev/null)
              [ -n "''${wid:-}" ] && break
            done
            if [ -n "''${wid:-}" ]; then
              h=$("$niri_bin" msg --json windows 2>/dev/null | "$py" -c '
    import sys, json
    want = sys.argv[1]
    for w in json.load(sys.stdin):
        if str(w.get("id")) == want:
            print(w["layout"]["window_size"][1]); break
    ' "$wid" 2>/dev/null)
              if [ -n "''${h:-}" ]; then
                "$niri_bin" msg action set-window-height --id "$wid" $((h + 1)) >/dev/null 2>&1
                sleep 1
                "$niri_bin" msg action set-window-height --id "$wid" "$h" >/dev/null 2>&1
                exit 0
              fi
            fi
          fi
        fi

        for a in 1 2 3; do
          sleep 3
          if kwin_nudge 1 && { sleep 1; kwin_nudge -1; }; then
            rm -f "$cache/.godwit-nudge.js"
            exit 0
          fi
        done
        rm -f "$cache/.godwit-nudge.js"
  '';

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

    ${nudge}/bin/godwit-nudge &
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

  meta = with lib; {
    description = "AI-native email client";
    homepage = "https://godwit.email";
    license = licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "godwit";
  };
}
