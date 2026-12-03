# transel —— 划词翻译 / 截图 OCR（上游 pannanxu/transel）
#
# 上游 Linux 只发 AppImage；这里用 appimageTools 解开，再按 Nix 方式重打包。
#
# 两个坑：
#   1. 预编译二进制请求 `libxdo.so.3`，而 nixpkgs 的 xdotool 4 提供
#      `libxdo.so.4`。Transel 只用 xdo_new / xdo_send_keysequence_window /
#      xdo_free，C 签名未变，故导出一份改过 SONAME 的 .4 作为 .3。
#   2. 划词 / OCR 需要 espeak-ng（朗读）、grim + slurp（截图）、wl-clipboard
#      （剪贴板），放进包装器的 PATH。
#
# 升级步骤：改 version / url / hash。AppImage 内的 `usr/lib/transel/` 是
# 自包含的，资源不依赖外部文件。
{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  autoPatchelfHook,
  makeWrapper,
  patchelf,
  xdotool,
  glibc,
  dbus,
  gtk3,
  glib,
  pango,
  cairo,
  gdk-pixbuf,
  at-spi2-atk,
  at-spi2-core,
  fontconfig,
  freetype,
  libxkbcommon,
  libxcb,
  libX11,
  libXext,
  libXrandr,
  libXi,
  libXtst,
  libXfixes,
  libXcomposite,
  libXdamage,
  libXrender,
  libappindicator-gtk3,
  libGL,
  libdrm,
  libgbm,
  vulkan-loader,
  zstd,
  openssl,
  espeak-ng,
  grim,
  slurp,
  wl-clipboard,
}:
let
  version = "0.3.1";

  src = fetchurl {
    url = "https://github.com/pannanxu/transel/releases/download/v${version}/Transel-${version}-x86_64.AppImage";
    hash = "sha256-BfB6C2MeCrraE0rb70eRNCSxngN2bidl7R9cmso/YDc=";
  };

  appimage = appimageTools.extract {
    pname = "transel-appimage";
    inherit version src;
  };

  # 预编译二进制请求 libxdo.so.3；nixpkgs 的 xdotool 只有 .4。
  xdo3 = stdenv.mkDerivation {
    pname = "libxdo3-shim";
    version = "1";
    dontUnpack = true;
    nativeBuildInputs = [ patchelf ];
    buildPhase = ''
      runHook preBuild
      mkdir -p $out/lib
      cp ${xdotool}/lib/libxdo.so.4 $out/lib/libxdo.so.3
      chmod u+w $out/lib/libxdo.so.3
      patchelf --set-soname libxdo.so.3 $out/lib/libxdo.so.3
      runHook postBuild
    '';
    installPhase = "runHook preInstall";
  };
in
stdenv.mkDerivation {
  pname = "transel";
  inherit version;

  src = appimage;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    glibc
    dbus
    gtk3
    glib
    pango
    cairo
    gdk-pixbuf
    at-spi2-atk
    at-spi2-core
    fontconfig
    freetype
    libxkbcommon
    libxcb
    libX11
    libXext
    libXrandr
    libXi
    libXtst
    libXfixes
    libXcomposite
    libXdamage
    libXrender
    xdo3
    libappindicator-gtk3
    libGL
    libdrm
    libgbm
    vulkan-loader
    zstd
    openssl
  ];

  # 除 NEEDED 外，渲染/截图路径还会 dlopen GL / Vulkan / X 扩展。
  appendRunpaths = lib.makeLibraryPath [
    libGL
    libdrm
    libgbm
    vulkan-loader
    libxkbcommon
    libxcb
    libX11
    libXext
    libXrandr
    libXi
    libXtst
    libXfixes
    libXcomposite
    libXdamage
    libXrender
    libappindicator-gtk3
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/transel
    cp -a usr/lib/transel/. $out/libexec/transel/
    chmod -R u+w $out/libexec/transel

    makeWrapper $out/libexec/transel/transel $out/bin/transel \
      --prefix PATH : ${
        lib.makeBinPath [
          espeak-ng
          grim
          slurp
          wl-clipboard
        ]
      }
    makeWrapper $out/libexec/transel/transel-cli $out/bin/transel-cli \
      --prefix PATH : ${
        lib.makeBinPath [
          espeak-ng
          grim
          slurp
          wl-clipboard
        ]
      }

    install -Dm644 ${./transel.desktop} $out/share/applications/transel.desktop
    install -Dm644 ${./transel.png} $out/share/icons/hicolor/256x256/apps/transel.png

    runHook postInstall
  '';

  meta = with lib; {
    description = "Selection translator with screenshot OCR and multi-provider comparison";
    homepage = "https://github.com/pannanxu/transel";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "transel";
  };
}
