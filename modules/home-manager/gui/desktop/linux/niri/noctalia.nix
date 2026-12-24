# Noctalia Shell 用户级配置
#
# 使用 Home Manager 自带的 programs.noctalia（比上游模块多 calendar 账户集成），
# 不 import 上游 homeModules.default，避免同一选项重复声明。
{
  lib,
  config,
  osConfig,
  myLib,
  ...
}:
let
  cfg = config.myHome.gui.wm.noctalia;
  desktopCfg = config.myHome.desktop;

  # DDC/CI 亮度：由主机声明的 mySystem.desktop.monitors 中 ddc = true 的输出
  # 派生（需硬件支持且主机已开 hardware.i2c）。内屏 eDP 走 sysfs backlight；
  # 在不支持的主机上 enable_ddcutil 只会让 noctalia 反复跑必然失败的 detect。
  ddcMonitors = lib.filter (m: m.ddc) osConfig.mySystem.desktop.monitors;
  useDdc = ddcMonitors != [ ];

  # 状态栏按输出开关：主机在 mySystem.desktop.monitors 里用 bar = false 标记
  # 不要状态栏的输出。Noctalia 的 bar 默认在**每块**连着的屏上都生成一份实例，
  # 唯一的逐屏开关是 [bar.<name>.monitor.<match>] 的 enabled = false。match 走
  # 连接名精确匹配，故直接用 m.name 原样作 match（DP-3 精确命中自己，不会被
  # DP-2 的描述误伤）。这段是 Nix 侧独有的表：运行时 state 的 [bar.default]
  # 只有标量键，不会遮蔽它（Noctalia 合并 config.toml 与 state 时逐键深合并）。
  barlessMonitors = lib.filter (m: !m.bar) osConfig.mySystem.desktop.monitors;
in
{
  options.myHome.gui.wm.noctalia.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "启用 Noctalia Shell 用户级配置";
  };

  config = lib.mkIf (cfg.enable && desktopCfg.enable && osConfig.programs.niri.enable) {
    programs.noctalia = {
      enable = true;

      # 这里的 settings 是出厂默认值：GUI 改动会写入运行时 state 并覆盖同键。
      # 故只声明需要版本控制的调色板与少量 bar 默认值，其余布局归 GUI。
      settings = {
        shell = {
          font_family = lib.mkForce myLib.theme.fontSans;

          # Mod+P 走 Noctalia 区域截图；Mod+Shift+P 由 niri 截窗后交 Noctalia 标注。
          # annotate 先进入标注器，directory 固定 ~/Pictures/screenshots。
          # 运行时 settings.toml 的同名段会覆盖这里，首次生效需删除该段后 config-reload。
          screenshot = {
            annotate = true;
            directory = "~/Pictures/screenshots";
          };
        };
        # 登录首张壁纸不播放过渡，避免与 Niri/壁纸首帧叠加拖慢显示；
        # 手动切换壁纸动画仍保留。运行时 settings.toml 同键会覆盖本默认值。
        wallpaper.transition_on_startup = false;
        theme = {
          # 桌面整体亮色。真源是 Noctalia theme mode，theme-apply 按它切换
          # GTK/Qt/图标/niri；壳层调色板用下面 customPalettes.mactahoe.light。
          mode = "light";
          # 自定义调色板才能同时固定中性灰与 #0088FF 强调色。
          # 运行时 settings.toml 的 theme.source 会覆盖本项。
          source = lib.mkForce "custom";
          custom_palette = lib.mkForce "mactahoe";

          # 保持为空：Noctalia 只提供自身调色板，应用主题由各应用自带或终端 ANSI 决定。
          # 运行时 settings.toml 的 [theme.templates] 段会覆盖这里。
          templates = {
            builtin_ids = [ ];
            community_ids = [ ];
          };
        };
        # bar 布局：这四项可以声明式 —— 它们没有密钥。bar 的其余键仍归 GUI。
        # 运行时 state 里的同键会遮蔽这里。
        bar.default = {
          background_opacity = 0.30;
          start = [ "workspaces" ];
          center = [ "date" ];
          end = [
            "tray"
            "clipboard"
            "notifications"
            "volume"
            "brightness"
            "session"
          ];
          # 逐屏覆盖：主机声明 bar = false 的输出在这里被关掉状态栏
          # （desktop 的 DP-1、DP-3）。表名为输出名，match 同名。
          monitor = lib.mkIf (barlessMonitors != [ ]) (
            lib.listToAttrs (
              map (
                m:
                lib.nameValuePair m.name {
                  match = m.name;
                  enabled = false;
                }
              ) barlessMonitors
            )
          );
        };
        # 不写 widget.cat.rave_mode：小部件本身由 GUI 持有，只声明它的一个子键会生成
        # 一个无 type 的 [widget.cat] 段，noctalia config validate 会报
        # `unrecognized widget type "cat"`。关掉 rave 动画改为 GUI 侧一次性步骤。
        brightness = {
          enable_ddcutil = useDdc;
          # 每个声明了 ddc = true 的输出各生成一条 ddcutil 后端映射
          monitor = lib.mkIf useDdc (
            lib.listToAttrs (map (m: lib.nameValuePair m.name { backend = "ddcutil"; }) ddcMonitors)
          );
        };
        audio = {
          # 不写 enable：noctalia 1.0 的配置校验把它判为 "unknown setting"
          # （noctalia config validate 实测报 audio.enable: unknown setting）
          enable_overdrive = true;
          enable_sounds = false;
          # 不写 sound_volume / volume_change_sound / notification_sound：
          # 这三个键服务的功能已被 enable_sounds = false 关掉，需要时由 GUI 写入
          # settings.toml。
          # 注意上面两个也是"出厂默认"而非"本机现状"，约定见 docs/themes.md。
        };
      };

      # 壳层调色板：色值取自 MacTahoe 调色板。当前桌面用 light（mode 见上）。
      # 不采用社区 ADW 方案：其文字层级、强调色与层叠方向不符合本仓库约定。
      customPalettes.mactahoe = {
        dark = {
          mPrimary = "#0088FF"; # 主强调色
          mOnPrimary = "#FFFFFF";
          mSecondary = "#2E7CF7"; # 同族第二蓝（按下/深色态）
          mOnSecondary = "#FFFFFF";
          mTertiary = "#4DACFF"; # 同族亮蓝，供渐变中段
          mOnTertiary = "#242424";
          mError = "#ED5F5D"; # 与 niri 的 urgent-color 同源
          mOnError = "#FFFFFF";
          mSurface = "#242424"; # 主面
          mOnSurface = "#DEDEDE"; # 主文字
          mSurfaceVariant = "#333333"; # 次级面：卡片 / 胶囊底
          mOnSurfaceVariant = "#AFAFAF"; # 次级文字
          # rgba(255,255,255,0.15) 发丝边压在 #242424 上的合成值
          mOutline = "#454545";
          # 主面与次级面之间的插值
          mHover = "#3D3D3D";
          mOnHover = "#FFFFFF";
          mShadow = "#000000";

          # 终端色槽：Catppuccin Frappe（亮色是 Latte），只供 Noctalia 的终端调色板。
          terminal = rec {
            background = "#303446";
            foreground = "#C6D0F5";
            cursor = "#F2D5CF";
            cursorText = background;
            # 选区取 Catppuccin 强调色 mauve
            selectionBg = "#CA9EE6";
            selectionFg = background;
            normal = {
              black = "#51576D";
              red = "#E78284";
              green = "#A6D189";
              yellow = "#E5C890";
              blue = "#8CAAEE";
              magenta = "#F4B8E4";
              cyan = "#81C8BE";
              white = "#B5BFE2";
            };
            bright = normal // {
              black = "#626880";
              white = "#A5ADCE";
            };
          };
        };

        # 亮色：角色映射与 GTK 侧同源（view_bg #ffffff / window_bg #f5f5f5 /
        # window_fg #363636 / headerbar_fg #575757；强调色与错误色两态同色）。
        light = {
          mPrimary = "#0088FF";
          mOnPrimary = "#FFFFFF";
          mSecondary = "#2E7CF7";
          mOnSecondary = "#FFFFFF";
          mTertiary = "#4DACFF";
          mOnTertiary = "#FFFFFF";
          mError = "#ED5F5D";
          mOnError = "#FFFFFF";
          mSurface = "#FFFFFF";
          mOnSurface = "#363636";
          mSurfaceVariant = "#F5F5F5";
          mOnSurfaceVariant = "#575757";
          mOutline = "#E0E0E0";
          mHover = "#EDEDED";
          mOnHover = "#242424";
          mShadow = "#000000";
          # 终端 16 色用 Catppuccin Latte。必须显式填：当前模式缺少 terminal 时
          # Noctalia 会自行推导，色相不可靠。槽位与 Frappe 那份一致。
          terminal = rec {
            background = "#EFF1F5";
            foreground = "#4C4F69";
            cursor = "#DC8A78";
            cursorText = background;
            selectionBg = "#8839EF";
            selectionFg = background;
            normal = {
              black = "#5C5F77";
              red = "#D20F39";
              green = "#40A02B";
              yellow = "#DF8E1D";
              blue = "#1E66F5";
              magenta = "#EA76CB";
              cyan = "#179299";
              white = "#ACB0BE";
            };
            bright = normal // {
              black = "#6C6F85";
              white = "#BCC0CC";
            };
          };
        };
      };
    };
  };
}
