# 游戏工具（Steam 客户端由系统模块 modules/nixos/desktop/steam.nix 提供）
{
  myLib,
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
myLib.guiAppModule config "steam" "启用游戏工具（MangoHud、GameMode、Gamescope 等）" {
  home.packages =
    with pkgs;
    [
      mangohud # 独立性能监控（非 Steam 原生应用可用 mangohud <app>）

      gamescope # 独立合成器（gamescope -- <app>）
      steamguard-cli # Steam 2FA 验证码 CLI
    ]
    # 系统已启用 GameMode（desktop.steam → programs.gamemode）时不再重复安装：
    # gamemode 包自带 com.feralinteractive.GameMode.service，会与系统 profile
    # 里的同一服务文件重复导出。没有系统 GameMode 的主机（如 laptop）仍需 HM 提供。
    ++ lib.optionals (!osConfig.programs.gamemode.enable) [ pkgs.gamemode ];
}
