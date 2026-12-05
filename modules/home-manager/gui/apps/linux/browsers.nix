# 浏览器
{
  lib,
  config,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.myHome.gui.apps.browsers;
  guiCfg = config.myHome.gui;
in
{
  imports = [ inputs.zen-browser.homeModules.beta ];

  options.myHome.gui.apps.browsers.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用浏览器应用";
  };

  config = lib.mkIf (cfg.enable && guiCfg.enable) {
    # Microsoft Edge 已于 2026-11-14 移除（包、外观 activation、niri 窗口规则与
    # docs/quirks.md 的圆角条目一并删除）；浏览器快捷键 Mod+Shift+B 现指向 Brave。
    #
    # Brave 已于 2026-11-03 从 nixpkgs 移除（维护者缺失 + 安全问题，硬 throw），
    # 由本仓库的 pkgs/brave 从官方 apt deb 自维护（FHS 环境 + Chromium 字体桥接，
    # 原因见包内注释与 docs/quirks.md）。默认浏览器仍由桌面「默认应用」自管。
    #
    # Zen browser — Firefox-based, from the community flake (beta channel)。
    # 可执行文件为 zen-beta；niri 的浏览器快捷键 Mod+Shift+B 现指向 Brave，
    # Zen 仍安装但未绑定快捷键，见 niri/config/binds/apps.kdl。
    home.packages = [ pkgs.brave ];

    programs.zen-browser = {
      enable = true;
      setAsDefaultBrowser = false;
      # 桌面条目的 Name 取自未包装包的 applicationName（beta 默认
      # "Zen Browser (Beta)"）。只改这一处让应用选择器显示 "Zen"；
      # 可执行名与条目 ID（zen-beta）保持不变。
      unwrappedPackage =
        inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.beta-unwrapped.override
          {
            applicationName = "Zen";
          };
    };

  };
}
