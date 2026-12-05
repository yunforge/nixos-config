# typora —— Markdown 编辑器（上游 Typora，v2 目前只发 beta 通道）
#
# 为什么自己打包：nixpkgs 的 typora 仍钉在 1.14.9；上游 2.0 只在
# https://download.typora.io/v2/linux 的 beta apt / rpm 仓库发布（当前
# 2.0.0~beta4），nixpkgs 尚未收录。这里直接跟官方 beta 仓库的 deb，升级不受
# nixpkgs 节奏影响。注意这是 beta：上游稳定渠道仍是 1.x，2.0 转正后可以
# 继续用本包（改 upstreamVersion 与哈希即可），或回退到 prev.typora。
#
# 版本号里的 `~`：deb 版本是 2.0.0~beta4，而 Nix store 路径不允许 `~`，故
# derivation 的 version 写成 2.0.0-beta4；URL 里保留上游原样的 upstreamVersion。
#
# 布局不能压平：Electron 的 app.asar、libffmpeg.so、icudtl.dat、locales 等都在
# opt/Typora 与二进制同级，二进制也以 $ORIGIN 找它们，故整目录放进 $out/opt。
# 包装器 $out/bin/typora 只负责 exec 真实二进制 typora-beta。
#
# 沙箱：deb 里的 chrome-sandbox 是 setuid（rwsr-xr-x），构建沙箱无法恢复该位，
# 故走 dpkg-deb --fsys-tarfile + tar --no-same-permissions（与 folo 同法）。
# 上游 postinst 会写 apt 源和 AppArmor profile，Nix 包不执行它；升级靠改本包。
#
# 升级步骤：
#   1. 取 beta 仓库的 Version / Filename / SHA256：
#      curl -fsSL https://download.typora.io/v2/linux/apt/dists/beta/main/binary-amd64/Packages
#   2. SHA256（十六进制）转 SRI：
#      nix hash convert --hash-algo sha256 --to sri <hex>
#   3. 改 upstreamVersion（保留 `~`）与 hash，version 同步改成 `-` 形式。
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeShellWrapper,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libsecret,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxtst,
  nspr,
  nss,
  pango,
  systemd,
  util-linux,
}:
let
  upstreamVersion = "2.0.0~beta4";
  version = "2.0.0-beta4";

  # DT_NEEDED 能解析到的库；autoPatchelfHook 用它们改 RPATH。
  libraries = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    systemd
  ];

  # Electron / Chromium 在运行时 dlopen，不在 DT_NEEDED 里，需经
  # LD_LIBRARY_PATH 提供（与 nixpkgs 的 typora 只补 libGL 同思路，多补了
  # deb Depends 里声明、但未进 NEEDED 的几个库）。
  runtimeLibraries = [
    libGL
    libnotify
    libsecret
    libxscrnsaver
    libxtst
    util-linux
  ];
in
stdenv.mkDerivation {
  pname = "typora";
  inherit version;

  src = fetchurl {
    # 官方站点与国内镜像同一份内容；镜像优先，避免大文件从主站拉取超时。
    urls = [
      "https://downloads.typoraio.cn/v2/linux/apt/pool/main/t/typora-beta/typora-beta_${upstreamVersion}_amd64.deb"
      "https://download.typora.io/v2/linux/apt/pool/main/t/typora-beta/typora-beta_${upstreamVersion}_amd64.deb"
    ];
    hash = "sha256-Vs+dEqathE63PFNnVELbSvhgSw0M5tWZlNYCrubQ5/g=";
  };

  # 没有源码可解包，deb 在 buildPhase 里展开。
  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeShellWrapper
  ];
  buildInputs = libraries;

  # 二进制自带 RPATH=$ORIGIN，bundled 的 libffmpeg / libEGL / libGLESv2 /
  # libvk_swiftshader / libvulkan 靠它查找；autoPatchelfHook 默认会把 $ORIGIN
  # 换成绝对路径，dlopen-only 的库就丢了，故保留。
  autoPatchelfFlags = [ "--preserve-origin" ];

  buildPhase = ''
    runHook preBuild
    mkdir -p extracted
    # 直接 dpkg-deb -x 会尝试恢复 chrome-sandbox 的 setuid 位，在构建沙箱里必失败。
    dpkg-deb --fsys-tarfile $src | tar -x --no-same-permissions -C extracted
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt
    cp -r extracted/opt/Typora $out/opt/
    chmod -R u+w $out/opt/Typora
    chmod 0755 $out/opt/Typora/chrome-sandbox

    # 真实二进制叫 typora-beta；对外命令与桌面条目仍叫 typora。
    # Wayland 参数沿用 nixpkgs 的 typora：系统已设 NIXOS_OZONE_WL=1，
    # 这里再要求会话确实是 Wayland（WAYLAND_DISPLAY 非空）才启用。
    makeShellWrapper $out/opt/Typora/typora-beta $out/bin/typora \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true --wayland-text-input-version=3}}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibraries}"

    install -Dm644 extracted/usr/share/icons/hicolor/512x512/apps/typora-beta.png \
      $out/share/icons/hicolor/512x512/apps/typora.png
    install -Dm644 extracted/usr/share/mime/packages/typora-beta.xml \
      $out/share/mime/packages/typora.xml
    install -Dm644 extracted/usr/share/otty/apps/typora.toml \
      $out/share/otty/apps/typora.toml

    # 上游桌面项 Exec 指向 /opt/Typora/typora-beta；改走包装器，名称与图标
    # 统一成 typora。StartupWMClass 保持上游的 typora-beta（窗口 app_id）。
    mkdir -p $out/share/applications
    cat > $out/share/applications/typora.desktop <<'EOF'
    [Desktop Entry]
    Name=Typora
    Exec=typora %U
    Terminal=false
    Type=Application
    Icon=typora
    StartupWMClass=typora-beta
    Comment=A minimal Markdown editor and reader.
    MimeType=text/markdown;text/x-markdown;application/x-typora-extension;application/x-typora-theme;x-scheme-handler/typora;
    Categories=Office;
    EOF

    runHook postInstall
  '';

  meta = with lib; {
    description = "A minimal Markdown editor and reader (2.0 beta)";
    homepage = "https://v2.typora.io";
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "typora";
  };
}
