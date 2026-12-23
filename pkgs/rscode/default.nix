# rscode —— 用 Rust + GPUI 重写的 VS Code（上游 rokartur/rscode）
#
# nixpkgs 未收录，故自维护。上游以 Apache-2.0 发布，每个版本在 GitHub Releases
# 提供各平台预编译包；这里取 Linux 的 tar.gz（x64 / arm64），不从源码编译。
#
# 它不是 Electron：主二进制 rscode（Rust）与 bun 同目录，resources/app/ 放扩展宿主
# 与内置扩展，扩展在 bun 的扩展宿主里运行。目录不能拆：主程序按自身位置找
# resources/app，bin/rscode 启动脚本按相对路径找主二进制与 resources/app/out/cli.js。
# 后者只是 CLI 分支的路径标志，文件本身不在包里，由 Rust 二进制识别后缀处理。
# 桌面项与图标由上游提供，保留 com.rokartur.rscode 的 desktop id 与原图标名。
#
# 运行时库：DT_NEEDED 直接链接 GTK3 / WebKitGTK 4.1 / Cairo / OpenSSL / SQLite /
# libxkbcommon，交给 autoPatchelfHook 与 wrapGAppsHook3；Vulkan 与 Wayland 是
# 运行时 dlopen，走 runtimeDependencies 写进 RPATH。curl 进 PATH 供扩展下载。
#
# product.json 的 updateUrl 被删除：应用内更新会把新版本写回只读的 store 目录，
# 必然失败（与上游 flake 相同做法）。升级统一改这里的版本与哈希。
#
# 注意：上游 nix/release.json 常滞后一个版本（1.151.0.4 发布时仍写 1.151.0.3），
# 不要照抄；以 release 资产名与 GitHub API digest / README 校验表为准。发布版本
# 是四位（1.151.0.4），product.json 内的 version 是三位（1.151.0）。
#
# 升级步骤：
#   1. 改 tag / version；
#   2. 从 GitHub API 取 linux-x64 / linux-arm64 tar.gz 的 digest（sha256:<hex>），
#      或用 release 说明的 SHA-256 表；转 SRI：
#        curl -sS -H 'User-Agent: nixos-config-maintainer' \
#          https://api.github.com/repos/rokartur/rscode/releases/latest \
#          | jq -r '.tag_name, (.assets[] | select(.name | test("linux-(x64|arm64)\\.tar\\.gz$")) | [.name, .digest] | @tsv)'
#        nix hash convert --hash-algo sha256 --to sri <hex>
#   3. nix build .#rscode 验证。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  jq,
  wrapGAppsHook3,
  cairo,
  glib,
  glib-networking,
  gtk3,
  libx11,
  libxcb,
  libxkbcommon,
  openssl,
  sqlite,
  webkitgtk_4_1,
  vulkan-loader,
  wayland,
  curl,
}:
let
  tag = "v1.151.0.5";
  version = "1.151.0.5";

  # 上游只发 x64 与 arm64 的 Linux 资产；资产名用 x64 / arm64。
  sources = {
    x86_64-linux = {
      arch = "x64";
      hash = "sha256-+OLbg0r/c0Nv2nEWpTtcMIuAMQAE/lPcomkkTOGHOkM=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-Fwourr1lBJ7kK900hAp57WyvKPAIbodXcTnVUylRCJ4=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system} or (throw ''
      rscode: 上游未发布 ${stdenv.hostPlatform.system} 的预编译包
      可用平台：linux-x86_64 / linux-aarch64
      见 https://github.com/rokartur/rscode/releases
    '');
in
stdenv.mkDerivation {
  pname = "rscode";
  inherit version;

  src = fetchurl {
    url = "https://github.com/rokartur/rscode/releases/download/${tag}/RSCode-${version}-linux-${source.arch}.tar.gz";
    inherit (source) hash;
  };

  sourceRoot = "RSCode-linux-${source.arch}";

  nativeBuildInputs = [
    autoPatchelfHook
    jq
    wrapGAppsHook3
  ];

  buildInputs = [
    cairo
    glib
    glib-networking
    gtk3
    libx11
    libxcb
    libxkbcommon
    openssl
    sqlite
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  runtimeDependencies = [
    vulkan-loader
    wayland
  ];

  # 预编译产物：不 configure / 不 build。上游已 strip --strip-debug，
  # 再 strip 只会破坏回溯符号。
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  # 由下面的 wrapGApp 手动包装主二进制；否则 hook 会把所有可执行文件各包一层。
  dontWrapGApps = true;

  # 删掉 updateUrl：应用内更新会尝试写回只读 store，必然失败。
  postPatch = ''
    jq 'del(.updateUrl)' resources/app/product.json > product.json.new
    mv product.json.new resources/app/product.json
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib
    cp -a . $out/lib/rscode
    ln -s $out/lib/rscode/bin/rscode $out/bin/rscode

    install -Dm644 com.rokartur.rscode.desktop \
      $out/share/applications/com.rokartur.rscode.desktop
    install -Dm644 rscode.png \
      $out/share/icons/hicolor/512x512/apps/rscode.png

    runHook postInstall
  '';

  postFixup = ''
    wrapGApp $out/lib/rscode/rscode \
      --suffix PATH : ${lib.makeBinPath [ curl ]}
  '';

  meta = {
    description = "Visual Studio Code, rebuilt in Rust";
    homepage = "https://github.com/rokartur/rscode";
    changelog = "https://github.com/rokartur/rscode/releases/tag/${tag}";
    license = lib.licenses.asl20;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "rscode";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
