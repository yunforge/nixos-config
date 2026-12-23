# giligili —— 第三方哔哩哔哩桌面客户端（上游 mengdehong/GiliGili）
#
# 上游用 Rust + GPUI 编写，GitHub Releases 提供各平台预编译包；Linux x64
# 只发 AppImage（另有 Flatpak 与 AUR，不适用于 NixOS），故取官方 AppImage
# 解包重打包（MIT 许可），不从源码编译。
#
# 目录不能改：AppImage 把 libmpv、libva、PulseAudio、GnuTLS、OpenSSL、
# libxkbcommon 等 57 个库放在 usr/lib，主二进制与 libmpv 通过 DT_NEEDED 或
# RPATH 使用它们。宿主库按上游 tools/xtask/src/bundle/linux/dependencies.rs
# 的 HOST 列表补齐；自带库不放进 buildInputs，避免被 nixpkgs 同名库顶替。
# 自带 libxkbcommon 默认找 /usr/share/X11/xkb 与 /usr/share/X11/locale，
# wrapper 用 XKB_CONFIG_ROOT 与 XLOCALEDIR 指到 nixpkgs 的数据目录。
#
# GPUI 会在运行时 dlopen Wayland / EGL / Vulkan / GL，autoPatchelfHook 只看
# DT_NEEDED，所以用 appendRunpaths 把整套库目录追加进 RUNPATH。
#
# 启动器复刻上游 scripts/linux/AppRun：无 GPU 设备的 X11 会话清空
# VK_ICD_FILENAMES（让 GPUI 回退 OpenGL）；--open-file 的相对路径按调用者
# 工作目录转绝对路径。
#
# Linux 应用内更新器只在存在 APPIMAGE 环境变量时才替换安装文件，本安装不设置
# 它，升级统一改这里的 tag / version / hash。
#
# 升级步骤：
#   1. 改 tag / version；
#   2. 取 GitHub API 资产 digest（sha256:<hex>）后转 SRI：
#        curl -sS -H 'User-Agent: nixos-config-maintainer' \
#          https://api.github.com/repos/mengdehong/GiliGili/releases/latest \
#          | jq -r '.assets[] | select(.name == "giligili-linux-x64.AppImage") | .digest'
#        nix hash convert --hash-algo sha256 --to sri <hex>
#   3. nix build .#giligili 验证。
{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  autoPatchelfHook,
  makeWrapper,
  expat,
  fontconfig,
  freetype,
  glib,
  gmp,
  libdrm,
  libGL,
  libgbm,
  libglvnd,
  libuuid,
  libx11,
  libxcb,
  vulkan-loader,
  wayland,
  xdg-utils,
  xkeyboard-config,
  zlib,
}:
let
  tag = "v0.1.24";
  version = "0.1.24";

  extracted = appimageTools.extract {
    pname = "giligili";
    inherit version;
    src = fetchurl {
      url = "https://github.com/mengdehong/GiliGili/releases/download/${tag}/giligili-linux-x64.AppImage";
      hash = "sha256-ImBgRzI0whMTBnttDq3jHdHCWsMxXKrMbf4u7ROPaM4=";
    };
  };

  # 宿主库：glib/GIO、libgbm、EGL/GL、Vulkan、Wayland client、X11/xcb、
  # fontconfig/freetype、zlib、libstdc++ 等，与上游 HOST 清单对应。
  libraries = [
    expat
    fontconfig
    freetype
    glib
    gmp
    libdrm
    libGL
    libgbm
    libglvnd
    libuuid
    libx11
    libxcb
    stdenv.cc.cc.lib
    vulkan-loader
    wayland
    zlib
  ];

  runtimeLibPath = lib.makeLibraryPath libraries;
in
stdenv.mkDerivation {
  pname = "giligili";
  inherit version;

  dontUnpack = true;

  # 预编译产物：不 configure / 不 build。strip 会改动自带的 libmpv，
  # shrink-rpath 会丢掉定位自带库所需的 $ORIGIN 条目。
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontShrink = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = libraries;

  # dlopen 的库不在 DT_NEEDED 里，autoPatchelfHook 找不到，手动追加 RUNPATH。
  appendRunpaths = runtimeLibPath;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/giligili
    cp -a ${extracted}/. $out/libexec/giligili/
    chmod -R u+w $out/libexec/giligili

    # AppImage 运行时文件由下面的启动器替代。
    rm -f $out/libexec/giligili/AppRun \
          $out/libexec/giligili/giligili.desktop \
          $out/libexec/giligili/giligili.svg \
          $out/libexec/giligili/.DirIcon

    install -Dm644 $out/libexec/giligili/usr/share/applications/giligili.desktop \
      $out/share/applications/giligili.desktop
    install -Dm644 $out/libexec/giligili/usr/share/icons/hicolor/scalable/apps/giligili.svg \
      $out/share/icons/hicolor/scalable/apps/giligili.svg
    sed -i '/^X-AppImage-Version=/d' $out/share/applications/giligili.desktop

    cat > $out/libexec/giligili/giligili-launcher <<'LAUNCHER'
    #!/usr/bin/env bash
    set -euo pipefail

    app_dir="@APPDIR@"
    export APPDIR="$app_dir"

    if [ -n "''${DISPLAY:-}" ] && [ -z "''${WAYLAND_DISPLAY:-}" ] &&
        [ ! -d /dev/dri ] && [ ! -e /dev/nvidiactl ] && [ ! -e /dev/dxg ] &&
        [ -z "''${VK_DRIVER_FILES+x}''${VK_ICD_FILENAMES+x}" ]; then
        export VK_ICD_FILENAMES=
    fi
    if [ "$#" -eq 2 ] && [ "$1" = --open-file ]; then
        case "$2" in
            ""|/*) ;;
            *) set -- "$1" "$PWD/$2" ;;
        esac
    fi

    exec "$app_dir/usr/bin/giligili" "$@"
    LAUNCHER
    substituteInPlace $out/libexec/giligili/giligili-launcher \
      --subst-var-by APPDIR "$out/libexec/giligili"
    chmod 0555 $out/libexec/giligili/giligili-launcher

    runHook postInstall
  '';

  preFixup = ''
    # 自带库必须排在最前：libmpv 与 libxkbcommon 是上游测试过的版本。
    makeWrapper "$out/libexec/giligili/giligili-launcher" "$out/bin/giligili" \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]} \
      --prefix LD_LIBRARY_PATH : "$out/libexec/giligili/usr/lib" \
      --prefix LD_LIBRARY_PATH : ${runtimeLibPath} \
      --set XKB_CONFIG_ROOT ${xkeyboard-config}/share/X11/xkb \
      --set XLOCALEDIR ${libx11}/share/X11/locale
  '';

  meta = with lib; {
    description = "Third-party Bilibili desktop client built with GPUI";
    homepage = "https://github.com/mengdehong/GiliGili";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "giligili";
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
  };
}
