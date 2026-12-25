# Linux 桌面会话聚合入口
#
# 与 GUI 应用（apps/）分开：这里管的是「桌面会话本身」——窗口管理器、
# Shell、主题、亮/暗切换与 Windows 应用接入。
# 默认应用（MIME 关联）不写死在仓库里，由桌面「默认应用」设置自行管理。
# 输入法只在系统层接线（modules/nixos/desktop），HM 侧不托管文件。
# 仅工作站（desktop/laptop）导入；macOS / server / wsl 均不导入。
#
# 门控：myHome.desktop.enable 控制本层，目录导入即生效，无中间层开关。
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  plasmaEnabled = config.myHome.desktop.enable && osConfig.services.desktopManager.plasma6.enable;
  kconfig = pkgs.kdePackages.kconfig;
  kreadconfig = "${kconfig}/bin/kreadconfig6";
  kwriteconfig = "${kconfig}/bin/kwriteconfig6";
in
{
  imports = [
    ./niri
    ./themes
    ./kwin-tile-gaps.nix
    ./kde-appearance.nix
    ./winapps.nix
    ./omarchy.nix
  ];

  config = lib.mkIf plasmaEnabled {
    # 用户把 plasma-baloorunner.service 屏蔽到 /dev/null 时，KRunner 仍启用
    # Baloo 查询，每次登录都会因 unit is masked 反复报错。仅在屏蔽存在且
    # krunnerrc [Plugins] 未显式设置该键时逐键写入 false，保留其他键。
    home.activation.balooKrunnerSearch = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      balooUnit="$HOME/.config/systemd/user/plasma-baloorunner.service"
      krunnerRc="$HOME/.config/krunnerrc"

      if [ "$balooUnit" -ef /dev/null ] \
        && balooSearch=$(${kreadconfig} --file "$krunnerRc" --group Plugins --key baloosearchEnabled --default __unset__) \
        && [ "$balooSearch" = __unset__ ]; then
        $DRY_RUN_CMD ${kwriteconfig} --file "$krunnerRc" \
          --group Plugins --key baloosearchEnabled false
      fi
    '';
  };
}
