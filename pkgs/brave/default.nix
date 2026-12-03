# brave —— Chromium 基座的隐私浏览器（上游 brave/brave-browser）
#
# 为什么自己打包：nixpkgs 于 2026-11-03 以「无维护者认领、无法及时修复安全问题」
# 为由把 brave / brave-origin 改成硬 throw。本仓库跟 nixpkgs master，需要它就得
# 自维护。上游 Linux 官方渠道是 apt 仓库
# `brave-browser-apt-release.s3.brave.com`（stable 频道），只发 deb。
#
# 为什么用 buildFHSEnv：Chromium 的 deb 依赖一整套 FHS 布局的运行时库
# （gtk3 / nss / cups / alsa / gbm / vulkan / X11 …），且 Chromium 运行时还会
# dlopen libsecret、wayland、libva、mesa。逐一手工 patchelf 不如 FHS 稳。
#
# ⚠️ 字体桥接（NixOS + Chromium 沙箱特有，勿拆）：
# Chromium 渲染进程经 syscall broker 读字体文件，白名单硬编码只有
# /usr/share/fonts 与 /usr/local/share/fonts；NixOS 的字体在 /nix/store，
# 由 /etc/fonts/conf.d 的 <dir> 声明，broker 一律拒绝，日志会刷
# `Could not find any font`、中文回退默认字形。这里把字体包收进一个
# buildEnv，再整体 ro-bind 到 FHS 内的 /usr/share/fonts（必须整体替换：
# bwrap 不能在只读挂载里创建挂载点），并给一个只扫 /usr/share/fonts、
# 故意不 include 宿主配置的 fontconfig。fontconfig 记录的是「走过的路径」，
# 所以渲染进程拿到的字体路径都在白名单内。
#
# 升级步骤：
#   1. 从 apt 仓库 Packages 取 stable 最大版本（必须 sort -V，不能取第一条）；
#   2. 记下 Filename 与 SHA256；
#   3. 改 version / url / hash（deb 里是十六进制，转 SRI：
#      nix hash convert --hash-algo sha256 --to sri <hex>）。
{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  buildFHSEnv,
  buildEnv,
  writeShellScriptBin,
  writeShellScript,
  writeText,
  # FHS 运行时库（deb 的 Depends + Chromium dlopen）
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cacert,
  cairo,
  cups,
  curl,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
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
  mesa,
  nspr,
  nss,
  pango,
  libpulseaudio,
  systemd,
  udev,
  vulkan-loader,
  wayland,
  xdg-utils,
  # 字体桥接
  pingfang-sc,
  noto-fonts-cjk-sans,
  noto-fonts-color-emoji,
  liberation_ttf,
  dejavu_fonts,
}:
let
  version = "1.100.62";

  # 上游 stable 的 deb；SHA256 与 apt Packages 元数据逐字一致。
  src = fetchurl {
    url = "https://brave-browser-apt-release.s3.brave.com/pool/main/b/brave-browser/brave-browser_${version}_amd64.deb";
    hash = "sha256-4nkzEZy96h7/5VsDF3u4OQmkFKl3YUS9LdSi6MoTcVU=";
  };

  app = stdenvNoCC.mkDerivation {
    pname = "brave-unwrapped";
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
      mkdir -p $out/opt/brave.com
      cp -a opt/brave.com/brave $out/opt/brave.com/
      mkdir -p $out/share
      cp -a usr/share/applications $out/share/ 2>/dev/null || true
      cp -a usr/share/icons $out/share/ 2>/dev/null || true
      cp -a usr/share/pixmaps $out/share/ 2>/dev/null || true
      runHook postInstall
    '';

    meta = {
      description = "Privacy-focused Chromium-based web browser";
      homepage = "https://brave.com";
      license = lib.licenses.mpl20;
      platforms = [ "x86_64-linux" ];
    };
  };

  # 字体目录：Chromium 的 broker 只认 /usr/share/fonts，故把它整体挂进去。
  # 包含系统默认的 liberation/dejavu，以及仓库的界面主字体与 CJK 兜底。
  fonts = buildEnv {
    name = "brave-fonts";
    paths = [
      liberation_ttf
      dejavu_fonts
      pingfang-sc
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
    ];
    pathsToLink = [ "/share/fonts" ];
    ignoreCollisions = true;
  };

  fontsConf = writeText "brave-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <!-- 自包含配置：故意不 include 宿主配置，conf.d 里的 /nix/store 字体目录
           会被 Chromium 沙箱 broker 拒绝，匹配到就直接回退。 -->
      <dir>/usr/share/fonts</dir>
      <cachedir prefix="xdg">fontconfig</cachedir>
    </fontconfig>
  '';

  fhs = buildFHSEnv {
    name = "brave-fhs";

    targetPkgs =
      pkgs: with pkgs; [
        alsa-lib
        at-spi2-atk
        at-spi2-core
        atk
        cacert
        cairo
        cups
        curl
        dbus
        expat
        fontconfig
        freetype
        gdk-pixbuf
        glib
        gtk3
        liberation_ttf
        libdrm
        libgbm
        libGL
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
        mesa
        nspr
        nss
        pango
        libpulseaudio
        systemd
        udev
        vulkan-loader
        wayland
        xdg-utils
      ];

    # 目标目录必须先存在，bwrap 才能 ro-bind 到它上面。
    extraBuildCommands = ''
      mkdir -p $out/usr/share/fonts
    '';

    extraBwrapArgs = [
      "--ro-bind ${fonts} /usr/share/fonts"
    ];

    # buildFHSEnv 的 runScript 是「可执行文件路径」，不是 shell 片段：
    # 它会拼成 `exec <runScript> "$@"`，多行 export 会被当成命令名。
    runScript = writeShellScript "brave-run" ''
      export CHROME_VERSION_EXTRA=stable
      export FONTCONFIG_FILE=${fontsConf}
      exec ${app}/opt/brave.com/brave/brave "$@"
    '';
  };
  launcher = writeShellScriptBin "brave" ''
    # 原生 Wayland 是仓库约定；需要 X11 时设 BRAVE_OZONE=x11 临时退回。
    exec ${fhs}/bin/brave-fhs --ozone-platform="''${BRAVE_OZONE:-wayland}" "$@"
  '';
in
stdenvNoCC.mkDerivation {
  pname = "brave";
  inherit version;

  dontUnpack = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 ${launcher}/bin/brave $out/bin/brave
    cp -a ${app}/share $out/share
    chmod -R u+w $out/share

    # deb 的桌面项指向 /usr/bin/brave-browser-stable；改走包装器。
    for f in $out/share/applications/*.desktop; do
      substituteInPlace "$f" \
        --replace-fail "/usr/bin/brave-browser-stable" "brave"
    done

    # deb 不往 hicolor 装图标，只在 /opt 里带 product_logo_*.png；
    # 桌面项的 Icon=brave-browser 需要能按名字解析，故补标准尺寸。
    for size in 16 32 48 128 256; do
      install -Dm644 "${app}/opt/brave.com/brave/product_logo_''${size}.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/brave-browser.png"
    done

    runHook postInstall
  '';

  meta = with lib; {
    description = "Privacy-focused Chromium-based web browser";
    homepage = "https://brave.com";
    license = licenses.mpl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "brave";
  };
}
