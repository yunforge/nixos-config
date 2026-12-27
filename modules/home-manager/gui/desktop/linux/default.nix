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
    ./solid-mtp.nix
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

    # KWin 每次登录都会为 kglobalshortcutsrc 中指向已不存在 desktop 的
    # [services][…] 段报 could not create a component。仅迁移旧值仍是预期值、
    # 目标 desktop 存在且旧 desktop 缺失的条目，不覆盖自定义快捷键。
    home.activation.staleDesktopShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      (
        rc="$HOME/.config/kglobalshortcutsrc"
        # HM 激活环境未必带全 XDG_DATA_DIRS（HM 包在 per-user profile），
        # 显式覆盖用户/系统 profile、用户目录与 XDG 目录。
        dirs=("''${XDG_DATA_HOME:-$HOME/.local/share}/applications" "$HOME/.nix-profile/share/applications"
          "/etc/profiles/per-user/${config.home.username}/share/applications"
          "/run/current-system/sw/share/applications" /usr/local/share/applications /usr/share/applications)
        IFS=: read -r -a xdgDirs <<< "''${XDG_DATA_DIRS:-}"
        for dir in "''${xdgDirs[@]}"; do
          [ -n "$dir" ] && dirs+=("$dir/applications")
        done
        has() { for dir in "''${dirs[@]}"; do [ -e "$dir/$1" ] && return 0; done; return 1; }
        key() { ${kreadconfig} --file "$rc" --group services --group "$1" --key _launch --default __unset__; }
        # Brave：brave-launch.desktop 已改名 brave-browser.desktop。
        if has brave-browser.desktop && ! has brave-launch.desktop \
          && old=$(key brave-launch.desktop) && [ "$old" = Meta+Shift+Return ]; then
          cur=$(key brave-browser.desktop)
          if [ "$cur" = __unset__ ]; then
            $DRY_RUN_CMD ${kwriteconfig} --file "$rc" --group services --group brave-browser.desktop \
              --key _launch "$old" || exit 1
          fi
          if [ "$cur" = __unset__ ] || [ "$cur" = "$old" ]; then
            $DRY_RUN_CMD ${kwriteconfig} --file "$rc" --group services --group brave-launch.desktop --key _launch --delete
          fi
        fi
        # Konsole：已从 Plasma 组件排除；仅当 Ghostty 已绑定同值时清掉重复。
        if has com.mitchellh.ghostty.desktop && ! has org.kde.konsole.desktop \
          && old=$(key org.kde.konsole.desktop) && [ "$old" = Meta+Return ] \
          && [ "$(key com.mitchellh.ghostty.desktop)" = "$old" ]; then
          $DRY_RUN_CMD ${kwriteconfig} --file "$rc" --group services --group org.kde.konsole.desktop --key _launch --delete
        fi
      )
    '';
  };
}
