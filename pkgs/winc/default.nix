# winc —— 更轻更快的原生 Rust 代码编辑器（上游 DEEIX-AI/Winc）
#
# nixpkgs 未收录，故自维护。上游 GPL-3.0-or-later，官网 https://winc.si，
# 每个版本发 deb / rpm / AppImage，这里取官方 x86_64 deb，升级只改 version + 哈希。
#
# 它不是 Electron：界面由自带的 tiny-skia / softbuffer 渲染，窗口层用 winit，
# 终端通过独立的 winc-pty 进程通信。主二进制 DT_NEEDED 只有 libc / libgcc / libm /
# libdl / libpthread；X11 / XCB / Xcursor / Xi / Xrandr / Wayland / xkbcommon /
# fontconfig 全部运行时 dlopen，故用 runtimeDependencies 把它们写进 RPATH。
#
# 目录约束（不要合并/挪动）：
#   - winc 与 winc-pty 必须同在 $out/bin：终端助手按主程序同级路径查找。
#
# 0.2.991 起上游不再在 deb 里附带 lib/winc/winc-server-*（Remote 模块的预编译
# 服务器），两个可执行文件都是普通动态 PIE，交给 autoPatchelfHook 正常处理即可。
# 旧版本曾因 static-pie 服务器关闭自动 patchelf 并在 postFixup 只 patch $out/bin；
# 若上游重新引入该目录，需要恢复那套处理。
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
  version = "0.2.991";

  # 上游只发 x86_64 与 aarch64 的 Linux 资产；本仓库只钉 x86_64。
  src = fetchurl {
    url = "https://winc.si/releases/Winc-${version}-linux-x64.deb";
    hash = "sha256-zh6d4JptBTSJqJL70vAStBwF1st7H2yYQRSVKUlp+Kg=";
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

  installPhase = ''
    runHook preInstall

    mkdir -p extracted
    dpkg-deb -x $src extracted

    # winc 与 winc-pty 必须同级（终端助手按主程序目录查找）。
    install -Dm755 extracted/usr/bin/winc $out/bin/winc
    install -Dm755 extracted/usr/bin/winc-pty $out/bin/winc-pty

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
