# winc —— 更轻更快的原生 Rust 代码编辑器（上游 DEEIX-AI/Winc）
#
# nixpkgs 未收录，故自维护。上游 GPL-3.0-or-later，官网 https://winc.si，
# 每个版本发 deb / rpm / AppImage，这里取官方 x86_64 deb，升级只改 version + 哈希。
#
# 它不是 Electron：界面由自带的 tiny-skia / softbuffer 渲染，窗口层用 winit，
# 终端通过独立的 winc-pty 进程通信。主二进制 DT_NEEDED 只有 libc / libgcc /
# libm / libdl / libpthread；X11 / XCB / Xcursor / Xi / Xrandr / Wayland /
# xkbcommon / fontconfig 全部运行时 dlopen，autoPatchelfHook 发现不了，故用
# runtimeDependencies 把它们写进 RPATH。
#
# 目录约束（不要合并/挪动）：
#   - winc 与 winc-pty 必须同在 $out/bin：终端助手按主程序同级路径查找。
#   - lib/winc/winc-server-<OS>-<arch> 必须留在 <exe>/../lib/winc：Remote 模块
#     推送到远端主机时按这个相对布局取预编译服务器。
#
# lib/winc 下的服务器是 static-pie：auto-patchelf 只跳过 ET_EXEC 且无 .interp 的
# 经典静态程序，不跳过 static-pie；patchelf --set-rpath 会重写段表并破坏其自重定位。
# 因此关闭自动 patchelf，在 postFixup 里只对 $out/bin 手动执行；同时 dontStrip，
# 让服务器与 deb 内文件逐字节一致。
#
# 应用内 Sparkle 自动更新对 store 无效（会把新版本写回只读目录），升级改这里。
#
# 升级步骤：
#   1. 改 version；
#   2. 官网 SHA256SUMS 取 Winc-<版本>-linux-x64.deb 的十六进制哈希，转 SRI：
#        curl -fsSL https://winc.si/releases/SHA256SUMS | grep 'linux-x64.deb'
#        nix hash convert --hash-algo sha256 --to sri <hex>
#   3. nix build .#winc 验证。
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  fontconfig,
  libxkbcommon,
  wayland,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
}:
let
  version = "0.2.441";

  # 上游只发 x86_64 与 aarch64 的 Linux 资产；本仓库只钉 x86_64。
  src = fetchurl {
    url = "https://winc.si/releases/Winc-${version}-linux-x64.deb";
    hash = "sha256-SVwNT9DWbQGwFc2U/vuGi5vpr5dLqkYGUkl2H3J+GwA=";
  };

  # dlopen 取用的库：写进 RPATH，dlopen 才能从主程序找到。
  runtimeLibs = map lib.getLib [
    fontconfig
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
  ];
in
stdenv.mkDerivation {
  pname = "winc";
  inherit version src;

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
  ];

  # DT_NEEDED 里的 libgcc_s 由 gcc 运行时提供；autoPatchelf 补 libc/libm。
  buildInputs = [ stdenv.cc.cc.lib ];

  runtimeDependencies = runtimeLibs;

  # 预编译产物：不 configure / 不 build。
  dontConfigure = true;
  dontBuild = true;

  # 见文件头：static-pie 的服务器不能被 patchelf 重写，也不能被 strip 改写。
  dontAutoPatchelf = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p extracted
    dpkg-deb -x $src extracted

    # winc 与 winc-pty 必须同级（终端助手按主程序目录查找）。
    install -Dm755 extracted/usr/bin/winc $out/bin/winc
    install -Dm755 extracted/usr/bin/winc-pty $out/bin/winc-pty

    # Remote 模块的预编译服务器，保留 deb 的 ../lib/winc 相对布局。
    mkdir -p $out/lib/winc
    cp -a extracted/usr/lib/winc/. $out/lib/winc/

    install -Dm644 extracted/usr/share/applications/winc.desktop \
      $out/share/applications/winc.desktop
    install -Dm644 extracted/usr/share/applications/winc-url-handler.desktop \
      $out/share/applications/winc-url-handler.desktop

    install -Dm644 extracted/usr/share/icons/hicolor/256x256/apps/winc.png \
      $out/share/icons/hicolor/256x256/apps/winc.png
    install -Dm644 extracted/usr/share/icons/hicolor/scalable/mimetypes/application-x-winc-project.svg \
      $out/share/icons/hicolor/scalable/mimetypes/application-x-winc-project.svg

    install -Dm644 extracted/usr/share/mime/packages/winc.xml \
      $out/share/mime/packages/winc.xml

    install -Dm644 extracted/usr/share/kio/servicemenus/winc-open-file.desktop \
      $out/share/kio/servicemenus/winc-open-file.desktop
    install -Dm644 extracted/usr/share/kio/servicemenus/winc-open-folder.desktop \
      $out/share/kio/servicemenus/winc-open-folder.desktop

    for action in extracted/usr/share/nemo/actions/*.nemo_action; do
      install -Dm644 "$action" "$out/share/nemo/actions/$(basename "$action")"
    done

    runHook postInstall
  '';

  # 只 patch 两个动态可执行文件；lib/winc 下的 static-pie 服务器保持原样。
  postFixup = ''
    autoPatchelf -- $out/bin
  '';

  meta = {
    description = "A lighter, faster desktop code editor";
    homepage = "https://winc.si";
    changelog = "https://github.com/DEEIX-AI/Winc/releases";
    license = lib.licenses.gpl3Plus;
    mainProgram = "winc";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
