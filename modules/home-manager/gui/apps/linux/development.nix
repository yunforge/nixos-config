# 开发工具
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.myHome.gui.apps.development;
  guiCfg = config.myHome.gui;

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

  # nixpkgs 因两个 CVE（#590447）把 clion 标记为 insecure，纯求值即失败：
  # CVE-2026-111497 是上游 2026.2.4.1 内置 .NET runtime 的漏洞；
  # CVE-2026-114938（Java4Shell）是自带 JDK 的漏洞。但 Linux 打包已把
  # clion-radler 的 dotnet 换成 nixpkgs 的 dotnet（runtime 10.0.15），并把自带
  # JDK 换成 nixpkgs 的 jetbrains.jdk-no-jcef（25.0.5.1，已修复 114938；仅有
  # Darwin 用自带 JDK），且所有原生库链接 nixpkgs brotli 1.2.1（修复版）。
  # 本构建实际不受这两个 CVE 影响，故只从 meta 剔除这两条。
  # 待 nixpkgs 收录 2026.3.0.2+ 并撤销标记后删除（NixOS/nixpkgs#590447）。
  clion = pkgs.jetbrains.clion.overrideAttrs (old: {
    meta = old.meta // {
      knownVulnerabilities = builtins.filter (
        v: !(lib.hasInfix "CVE-2026-111497" v) && !(lib.hasInfix "CVE-2026-114938" v)
      ) (old.meta.knownVulnerabilities or [ ]);
    };
  });
in
{
  options.myHome.gui.apps.development.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用开发工具应用";
  };

  config = lib.mkIf (cfg.enable && guiCfg.enable) {
    home.packages = with pkgs; [
      (wrapJb "clion" clion)
      zed-editor
      winc # 代码编辑器（原生 Rust，自维护包见 pkgs/winc）
      geetree # Git 客户端（闭源 GPUI，自维护包见 pkgs/geetree）
      qtcreator # QT
      heidisql # 数据库
    ];
  };
}
