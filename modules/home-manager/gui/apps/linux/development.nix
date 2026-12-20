# 开发工具
{
  lib,
  myLib,
  config,
  pkgs,
  ...
}:
let

  # skiko 渲染层依赖的运行时库。nixpkgs master 的 jetbrains 包装器把
  # LD_LIBRARY_PATH 清空，导致 libskiko-linux-x64.so 加载不到 libGL.so.1，
  # 所有 JB 产品 UI 渲染崩溃（UnsatisfiedLinkError: BitmapKt._nMake）。
  skikoLibs = lib.makeLibraryPath [
    pkgs.libglvnd
    pkgs.libx11
    pkgs.fontconfig
    pkgs.stdenv.cc.cc.lib
  ];

  # 在 JetBrains 启动脚本 exec 前注入 LD_LIBRARY_PATH
  wrapJb =
    binName: pkg:
    pkg.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        sed -i '/^exec -a/i export LD_LIBRARY_PATH="${skikoLibs}"''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}' "$out/bin/${binName}"
      '';
    });

  # nixpkgs 因两个 CVE（#590447）把 clion 标记为 insecure，纯求值即失败。
  # Linux 包已把 .NET runtime / JDK 换成 nixpkgs 的修复版本，原生库也链接
  # 修复后的 brotli，实际不受影响；这里只从 meta 剔除这两条。上游撤销标记后删除。
  clion = pkgs.jetbrains.clion.overrideAttrs (old: {
    meta = old.meta // {
      knownVulnerabilities = builtins.filter (
        v: !(lib.hasInfix "CVE-2026-111497" v) && !(lib.hasInfix "CVE-2026-114938" v)
      ) (old.meta.knownVulnerabilities or [ ]);
    };
  });
in
myLib.guiAppModule config "development" "启用开发工具应用" {
  home.packages = with pkgs; [
    (wrapJb "clion" clion)
    winc # 代码编辑器（原生 Rust，自维护包见 pkgs/winc）
    rscode # 代码编辑器（Rust 重写的 VS Code，自维护包见 pkgs/rscode）
    geetree # Git 客户端（闭源 GPUI，自维护包见 pkgs/geetree）
    qtcreator # QT
    heidisql # 数据库
  ];
}
