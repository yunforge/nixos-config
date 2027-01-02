# 浏览器
{
  lib,
  myLib,
  config,
  osConfig,
  pkgs,
  inputs,
  ...
}:
let
  # Gecko 的「使用系统代理」会读取会话 http_proxy，把全部请求先送到 FlClash；
  # 这里用根据 GEOSITE.dat 生成的 PAC 把国内域名在浏览器侧就切成 DIRECT。
  zenPac = "${config.xdg.configHome}/zen/zen-cn-direct.pac";
  geosite = "${config.xdg.dataHome}/com.follow.clash/GEOSITE.dat";
  zenPacScript = pkgs.writeShellScript "zen-pac" ''
    exec ${pkgs.python3}/bin/python3 -I ${./flclash/zen-pac.py} \
      --geosite ${lib.escapeShellArg geosite} \
      --output ${lib.escapeShellArg zenPac} \
      --proxy ${lib.escapeShellArg "127.0.0.1:${toString osConfig.mySystem.proxy.port}"}
  '';
in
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
    extraPrefs = ''
      lockPref("network.proxy.type", 2);
      lockPref("network.proxy.autoconfig_url", "file://${zenPac}");
    '';
  };

  home.activation.zenPac = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${zenPacScript}
  '';

  # GEOSITE.dat 由 FlClash 核心自动更新，定期重生成；内容未变时不落盘。
  systemd.user.services.zen-pac = {
    Unit.Description = "按 FlClash GEOSITE.dat 生成 Zen 分流 PAC";
    Service = {
      Type = "oneshot";
      ExecStart = zenPacScript;
    };
  };

  systemd.user.timers.zen-pac = {
    Unit.Description = "定期刷新 Zen 分流 PAC";
    Timer = {
      OnBootSec = "2min";
      OnUnitActiveSec = "1h";
      Unit = "zen-pac.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
// {
  imports = [ inputs.zen-browser.homeModules.beta ];
}
