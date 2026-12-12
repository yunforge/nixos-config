# 浏览器
{
  myLib,
  config,
  pkgs,
  inputs,
  ...
}:
myLib.guiAppModule config "browsers" "启用浏览器应用" {
  # Brave 由本仓库的 pkgs/brave 从官方 apt deb 自维护（FHS 环境 + Chromium
  # 字体桥接，见包内注释与 docs/quirks.md）；默认浏览器由桌面「默认应用」管理。
  #
  # Zen Browser（社区 flake，beta）：可执行 zen-beta，未绑定快捷键；
  # 浏览器快捷键 Mod+Shift+B 指向 Brave。
  home.packages = [ pkgs.brave ];

  programs.zen-browser = {
    enable = true;
    setAsDefaultBrowser = false;
    # 只改未包装包的 applicationName，让应用选择器显示 "Zen"；
    # 可执行名与条目 ID（zen-beta）保持不变。
    unwrappedPackage =
      inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.beta-unwrapped.override
        {
          applicationName = "Zen";
        };
  };

}
// {
  imports = [ inputs.zen-browser.homeModules.beta ];
}
