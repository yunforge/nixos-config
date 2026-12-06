# macOS GUI 管理：系统默认值 + Homebrew GUI 应用
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.darwin.gui;
  darwinCfg = config.mySystem.darwin;
in
{
  options.mySystem.darwin.gui.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用 macOS GUI 配置（系统默认值 + Homebrew 应用）";
  };

  config = lib.mkIf (cfg.enable && darwinCfg.enable) {
    # macOS 系统设置
    system.defaults = {
      # Finder
      finder.AppleShowAllExtensions = true;
      finder.FXEnableExtensionChangeWarning = false;
      finder.ShowPathbar = true;
      finder.ShowStatusBar = true;

      # Dock
      dock.autohide = true;
      dock.mru-spaces = false;
      dock.show-recents = false;

      # 键盘
      NSGlobalDomain.AppleKeyboardUIMode = 3;
      NSGlobalDomain.KeyRepeat = 2;
      NSGlobalDomain.InitialKeyRepeat = 15;

      # 触控板
      trackpad.Clicking = true;
      trackpad.TrackpadRightClick = true;

      # 登录
      loginwindow.GuestEnabled = false;
    };

    # Homebrew GUI 应用
    homebrew = {
      enable = true;
      # 声明式管理 Homebrew：激活时卸载 Brewfile 之外的包，但不删除 cask 的
      # 关联文件/偏好（"zap" 会连数据一起删）。手工 brew install 的包会被移除，
      # 需要保留的先加入 casks/formulae。autoUpdate 保持默认 false：激活不联网、
      # 可幂等；升级 Homebrew 用显式 `brew update` / `brew upgrade`。
      onActivation.cleanup = "uninstall";

      # Homebrew 4.x 起 cask 已并入核心 tap，无需额外 tap homebrew/cask
      # GUI 应用
      # ghostty / vscode：用户配置由 HM 的 modules/home-manager/gui/apps/shared/
      # 跨平台共享，程序本体在 macOS 侧由这里的 cask 安装（Linux 走 HM 装包）；
      # 与「工具配置共享 ≠ 安装方式相同」的分层约定一致。
      # brave 不在此列：Linux 侧 brave 已于 2026-11-03 从 nixpkgs 移除（硬 throw），
      # 本仓库统一改为 ~/Apps 自维护，macOS 侧也不再由 brew cask 安装。
      casks = [
        "ghostty"
        "visual-studio-code"
        "obsidian"
      ];

      # 字体
      caskArgs = {
        fontdir = "/Library/Fonts";
      };
    };
  };
}
