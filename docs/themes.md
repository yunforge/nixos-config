# 主题与外观

配置位置：`modules/home-manager/gui/desktop/linux/niri/noctalia.nix`（**Noctalia 调色板；模板已停用**）+ `modules/home-manager/gui/desktop/linux/themes/variants.nix`（GTK/Qt/图标 的亮暗接线与 `theme-apply`）+ `modules/home-manager/gui/desktop/linux/themes/default.nix`（Qt/GTK）+ `modules/home-manager/gui/desktop/linux/niri/default.nix`（Niri 结构与非配色项）。

整个桌面有**两套外观**，真源是 Noctalia 的 theme mode（状态栏那个主题图标，`noctalia msg theme-mode-toggle`）：
切一下，壳层（macOS 中性灰 + 单一强调色）与工作区（Catppuccin）各自在亮/暗两态之间换，而
「壳层冷中性 / 工作区低饱和」这些约定不变。**Noctalia 只负责自己的状态栏/面板调色板**；
各应用的主题文件自 2026-11-17 起不再由它渲染（eza/fish 跟随终端 ANSI，btop/yazi 用自带主题，
niri 用内置默认色，见「Noctalia 不再渲染应用主题」一节）。GTK/Qt 仍走 `theme-apply`
翻软链的老机制（GTK 用 WhiteSur-Dark / WhiteSur-Light）；图标固定 `WhiteSur-light`，不随亮暗切换。
下面几节里的具体取值以各节标注的亮暗为准；未标注的仍按**暗色那一套**记录。

## 亮/暗切换

**真源只有一个**：Noctalia 的 theme mode。它带两个执行者：

1. **Noctalia 自己**（`theme.templates`，见下节）—— 只切换状态栏/面板的调色板；模板列表已清空，
   不再渲染各应用的主题文件（2026-11-17）。
2. **`theme-apply`**（`modules/home-manager/gui/desktop/linux/themes/variants.nix`）—— 只管 Noctalia 不接管的
   那几个面：GTK3/GTK4/图标/Qt（Kvantum 的 kvconfig；niri 不用它，Plasma 用它）与 niri 概览底色。做法是把两套变体都
   生成到 `~/.config/theme-variants/`，脚本把活文件软链指到当前模式、写 dconf
   （`color-scheme` / `gtk-theme` / `icon-theme` / 窗口按钮位置）；登录时跑一次，之后由 path 单元
   盯 Noctalia 的 state 目录触发（盯目录是因为它保存走 temp+rename，盯文件会漏事件）。

哪些东西怎么跟：

| 面 | 跟的方式 | 运行中的实例 |
|---|---|---|
| GTK3/GTK4、图标、Qt | `theme-apply` 翻软链 + 写 dconf（Kvantum 的 kvconfig 切到 WhiteSur，供 Plasma 的应用风格使用） | GTK 多数要重开；Kvantum 见 `kde-appearance.nix` |
| GTK4 的主题本体 | 一份**模式无关**的 `gtk.css`（浅色整份包在 `@media (prefers-color-scheme: light)` 里） | color-scheme 一变就重算，无需重开 |
| niri 装饰色（焦点环 / 标签指示器 / 插入提示 / 最近窗口高亮） | 已删除 `noctalia.kdl`，用 niri 内置默认色（`include` 为 optional） | niri watch 到即重载 |
| niri 概览底色 | `theme-apply` 翻 `niri-colors/overview.kdl` 软链 | niri watch 到即重载 |
| btop | 自带 `Default` 主题（`color_theme = "Default"`） | 下次启动生效 |
| yazi | 自带默认 flavor（未配置 `theme.flavor`） | — |
| eza / fish | 跟随终端 ANSI 16 色（删除 Noctalia 生成文件后） | fish 新开 shell 生效 |
| ghostty | **不跟随**：固定内置暗色主题 `Catppuccin Frappe`（见 `docs/ghostty.md`） | 改主题要 `ctrl+shift+,` 或新开窗口 |
| fastfetch config | 登记进 `myHome.appearance.switchTargets`，翻软链（logo 用内置字符图，不区分亮/暗） | 下次启动生效 |
| nvim | 翻一份 `mode.lua`，`theme.lua` 据此设 `vim.o.background`，catppuccin `flavour="auto"` | 要重进（或 `:colorscheme catppuccin`） |
| tmux | 颜色全用 ANSI 名称，配色由终端提供 | 随终端自动跟 |

**降级 / 不跟随的三个面**（有意为之，写在这里免得以后重复怀疑）：

- **fastfetch 不跟随 Noctalia。** 上游有 community 模板，但它的 `apply.sh` 要求 `config.jsonc`
  是**严格 JSON**（带注释直接报错退出），而本仓库那份的注释里写着 10 阶渐变的对比度算据、
  不能丢；且 `apply.sh` 会改写 `config.jsonc`（HM 只读软链）里的 `logo` / `display` 两段。
  继续走 `theme-apply` 翻软链：亮色那份的 10 阶渐变是**重算亮度**的，色相/彩度与暗色相同
  （推导见 `assets/fastfetch/nixos-01-light.jsonc` 顶部注释）。
- **gtk3/gtk4/qt 三个 builtin 模板不启用** —— GTK/Qt 保持 WhiteSur 自打包完整主题，见「主题栈」。
- **bat 不跟随 Noctalia（社区模板已失效）。** 上游 `bat` 社区模板往 `~/.config/bat/config`
  写 `--theme=noctalia` 并渲染 `themes/noctalia.tmTheme`，但那个文件现由 `programs.bat`
  接管（`modules/home-manager/common/shell/default.nix`），它的 `apply.sh` 开头
  `touch "$config_file"` 打在 HM 只读软链上会以非 0 退出（实测 `Read-only file system`，
  Noctalia 只记日志、不损坏文件）。改为 HM 侧固定 `theme = "auto"` +
  `theme-dark = "Catppuccin Frappe"` / `theme-light = "Catppuccin Latte"`：bat 查终端背景色
  （OSC 10/11）自己选，两态仍是 Catppuccin（与终端 16 色同源），亮/暗照样跟。
  **已知边界**：stdout 不是终端时（管道、fzf 的 Ctrl-T 预览）bat 不做探测，会回落自带默认
  主题（Monokai）—— 与跟随无关，是 bat 自身行为；要固定主题就显式 `--theme=` 或设
  `BAT_THEME`。模板渲染已停用（见下节），无需再处理。

## Noctalia 不再渲染应用主题（2026-11-17）

`settings.theme.templates` 已清空（`builtin_ids` / `community_ids` 都是 `[]`）。Noctalia 现在
只负责自己的状态栏/面板调色板，不再向任何应用写主题文件。各面当前的行为：

| 面 | 现在跟谁 |
|---|---|
| `ls`（eza） | 删除 `~/.config/eza/theme.yml` 后，eza 回落到内置主题（ANSI 颜色名），跟随终端 16 色 |
| fish 语法高亮 | 删除 `~/.config/fish/conf.d/noctalia-colors.fish` 后，用 fish 内置主题，跟随终端 16 色 |
| btop | `color_theme = "Default"`（自带主题） |
| yazi | 未配置 `theme.flavor`，用自带默认主题 |
| niri 装饰 | `~/.config/niri/noctalia.kdl` 已删除；`config.kdl` 的 `include` 是 `optional=true`，用 niri 内置默认色 |
| fzf / glow / lazygit / tmux / ghostty / qt5ct / qt6ct | 生成的主题文件未被任何配置引用，可直接删除 |

模板源码已于 2026-11-25 删除；`customPalettes.mactahoe` 的 `terminal` 色块仍保留，
它供终端调色板使用，见「双层配色模型」一节。

⚠️ 运行时 `~/.local/state/noctalia/settings.toml` 里的 `[theme.templates]` 段会**整体覆盖**
Nix 里的空列表。停用时必须把运行时那段删一次，再 `noctalia msg config-reload`，否则 Noctalia
会在下次换调色板时把这些文件重新生成一遍。

## 主题栈

| 项目 | 主题 | 说明 |
|------|------|------|
| GTK3 | **WhiteSur-Dark / WhiteSur-Light** | nixpkgs 的 `whitesur-gtk-theme`，与 KDE 侧同源；亮暗切换由 `theme-apply` 翻 `settings.ini` 软链 |
| GTK4 / libadwaita | **WhiteSur-Dark / WhiteSur-Light** | 须显式设 `gtk.gtk4.theme` 或由 `variants.nix` 生成 `gtk-4.0/gtk.css`：HM 26.05 起其默认值为 `null`，不设就不会生成 `gtk-4.0/gtk.css`，应用会退回原生 Adwaita |
| color-scheme | **dark** | `gtk.colorScheme`；写 dconf `color-scheme=prefer-dark` 与 GTK4 的 `gtk-interface-color-scheme=2`，libadwaita 依此判定深色 |
| 图标 | **WhiteSur-light** | nixpkgs 的 `whitesur-icon-theme`，macOS 风格；GTK 侧写 dconf，KDE 侧写 `kdeglobals [Icons] Theme`（`kde-appearance.nix`）。亮暗都固定用浅色变体 |
| 光标 | **Bibata-Modern-Ice** | 名字来自 `lib/default.nix` 的 `myLib.theme.cursor`；Niri 从 `config/visual/cursor.kdl` 导出 24 逻辑像素，XWayland 光标由 Niri 按所在输出缩放；软链到 `~/.local/share/icons` 供 XWayland 查找。Bibata 只内嵌 16/20/22/24/28/32/36/40/… 整数档。**另有一份 `icons/default` 指向同一主题**：XWayland 上的 Qt5（微信）会退到字面量 `default`，缺它即回落 X 核心字体光标，见 `docs/quirks.md`。KDE 侧由 `kde-appearance.nix` 在激活时写 `kcminputrc`，NixOS 不再全局注入 `XCURSOR_*` |
| Qt | **niri：GTK3；Plasma：Kvantum/WhiteSur** | 全局 `qt.style.name = null`，不导出 `QT_STYLE_OVERRIDE`（原因见 `docs/quirks.md`：Kirigami 白字压白底）；`QT_QPA_PLATFORMTHEME=gtk3` 只在 niri 会话注入（`niri-colors/environment.kdl`），由 qtbase 自带的 `libqgtk3.so` 读取 GTK 的 PingFang SC 12pt 与 WhiteSur 图标。**不能用 `adwaita`**：nixpkgs 的 adwaita-qt 只提供 QStyle，缺 `platformthemes/libqadwaita.so`，Qt 会静默回退 9pt 默认字体（见 `docs/quirks.md`）。Plasma 侧由 `kde-appearance.nix` 写 `kdeglobals [KDE] widgetStyle=kvantum`（上游浅色 key），kvconfig 的主题是 `WhiteSur`（浅色 QPalette 命中 `WhiteSur.kvconfig`） |
| SDDM 登录界面 | WhiteSur | 登录器换成 SDDM（Wayland greeter，不装 X server）；greeter 主题用自打包的 `whitesur-sddm-theme`（`WhiteSur-dark`，取自 WhiteSur-kde 的 6.2 变体），它仿 KDE Breeze，需把 `plasma-workspace` / `libplasma` / `plasma5support` / `kirigami` / `qt5compat` / `qtsvg` 放进 `services.displayManager.sddm.extraPackages` 供 greeter 的 QML 导入路径解析（否则黑屏 / 白屏），光标声明 `CursorTheme=Bibata-Modern-Ice`。全部在 `modules/nixos/desktop/sddm.nix` |
| Niri 装饰配色 | **niri 内置默认** | Noctalia 不再渲染 `~/.config/niri/noctalia.kdl`；HM 只留结构项（宽度、几何、阴影），见下文 |
| Niri 概览底色 | MacTahoe 同源 | `niri-colors/overview.kdl`，暗 `#242424` / 亮 `#FFFFFF`（Noctalia 的 niri 模板不管这一项） |
| Noctalia Shell | **自定义调色板 `mactahoe`** | `customPalettes.mactahoe`，色值取自 MacTahoe（与 GTK/Qt 旧主题同源，换成 WhiteSur 后仍沿用）；界面字体 PingFang SC。**Nix 声明调色板、bar 的透明度与控件布局，以及逐屏开关**，其余 bar 设置由 GUI 管理；只影响状态栏/面板，不再渲染应用主题，见下文 |

## 字体

- 界面字体：PingFang SC 苹方（12pt；`pkgs/pingfang-sc` 自维护 unfree 包，家族名常量 `myLib.theme.fontSans`；KDE 侧由 `kde-appearance.nix` 写进 `kdeglobals`，与 GTK / fontconfig 同源）
- 中文衬线阅读：LXGW WenKai（霞鹜文楷）
- 代码 / 终端：Maple Mono Normal NL NF（CN）—— 特意取 `-unhinted` 构建
- 中文回退：PingFang SC 缺字（谚文、罕用汉字）→ Noto Sans CJK SC（`defaultFonts.sansSerif` 第二项 + localConf 别名 append 双保险）；等宽家族 → LXGW WenKai Mono → Noto Sans Mono CJK SC

**字形渲染：灰度 + 不 hinting**（`modules/nixos/core/locale.nix`）。hinting 把笔画对齐到像素网格、次像素渲染借 R/G/B 子像素换横向分辨率；两者都是为小字号抢清晰度，代价是字形失去原本比例、字边出现彩边 —— 这里两个都不要，与 macOS 自 Mojave 起的取向一致。autohint 与字体选型尤其矛盾：等宽字体特意选了 `-unhinted` 构建（同一包有 hinted 变体而没选），而 autohint 正是对**没有自带 hinting** 的字体生效的开关。

## Niri 视觉细节

- 窗口间距 8px（见下），单列工作区自动居中（有意为之的"专注模式"，`Mod+Alt+F` 可把单列铺满）
- 焦点环 1px（颜色用 niri 内置默认，Noctalia 不再渲染）
- 窗口圆角 **8px**（`windowrules.kdl` 的 `geometry-corner-radius`），禁用边框。取值参考 Omarchy 的 8（原为 macOS 阶梯的 24），见下
- 标签指示器在列右侧，圆角 2px（3px 宽的条，半径 ≥ 半宽就是胶囊，不超过窗口圆角）；**仅当列进入 tabbed 显示模式（`Mod+W`）时出现**
- 概览缩放 0.50，背景暗 `#242424` / 亮 `#FFFFFF`
- `recent-windows` 高亮框圆角 8px（与窗口圆角同档；Omarchy 无对应项）
- 模糊 `passes 4 / offset 5.0 / saturation 1.10`；终端（Ghostty）`opacity 0.80`，取值按亮壁纸下的文字对比定，见 `frosted-glass.kdl`
- 窗口阴影由合成器提供（`shadow { on }`，参数由 MacTahoe 自己的 CSD 阴影反推，见下）
- 窗口开/关动画 220ms / 180ms（退场比入场快；scale 0.96→1.0 + 淡入，不用自定义波纹 shader）

### 圆角为何是 8px（原为 macOS 的 24）

**当前取 8**，参考 Omarchy（Arch + Hyprland）：它默认是直角（`decoration.rounding = 0`，手册
给出的圆角档是 **8**）；原来的 24 照 macOS 的 concentricity 阶梯取、与 MacTahoe-Dark 主题自己
的窗口档 1:1，看下来太圆，故降档。

**未解**：主题内层仍有 `19 / 18 / 16 / 14 / 12` 的圆角，比窗口的 8 更圆 —— 正是下面
「内层不能比外层更圆」那条的反面。压平内层要用 `gtk.gtk{3,4}.extraCss` 覆盖 5 个以上选择器
（主题更新后会静默失配），还没做；先看视觉能否接受，不行就在「降档 + 压内层」与「回到主题
自己的 24」之间选。

#### 原 24 的推导（判据仍适用，数值已不再沿用）

Apple 在 WWDC 2025 的 *Build an AppKit app with the new design* 里把新设计概括为 **concentricity**：每个内层元素的曲率都落在容器圆角之内（`r_inner = r_outer − inset`），而且**窗口圆角随窗口样式变化**：

> *“Windows with toolbars now use a larger radius … Titlebar-only windows retain a smaller corner radius.”*

对应数值：Tahoe 的标题栏型窗口默认为 **16**，带工具栏的用更大的半径；Sequoia（macOS 15）为 **10**（来源：`m4rkw/macos-corner-fix` 的对照表）。

此前用的 MacTahoe-Dark 在 `gtk-4.0/gtk.css` 里实现的正是这套阶梯，基准 **24**；现在换成的
WhiteSur 窗口档是 **12**。niri 的窗口圆角仍固定为 8（见上），逐行对照表的旧值在
`modules/home-manager/gui/desktop/linux/niri/config/windowrules.kdl`（表只此一份 —— 那里才是改的时候会打开的文件）。

**当初为何取 MacTahoe 的 24 而不是字面的 16**：内层元素是 18/19px，把窗口压到 16 会让内层比外层更圆，必须连带重写窗口 + 侧边栏 + notebook + tab 共 5 个选择器（via `gtk.gtk{3,4}.extraCss`），且主题更新后会静默失配。取 24 则**零主题覆盖**，而且 GTK 自绘（24）与不自绘圆角的应用（Electron / Chromium / X11：VSCode、Discord、QQ、Telegram、Zotero、Typora、Anki、Steam）终于一致——这才是这套圆角在修的事。macOS 的 24 属于"带工具栏窗口"那一档，与本机以工具栏密集型应用为主的实际场景相符。换成 WhiteSur（窗口档 12）后，niri 的窗口圆角仍是 8，上面这段只作历史保留。

**阴影：由合成器接管（之前的"代价"已消解，而且我之前的判断也算错了）**

我把 `clip-to-geometry` 的影响误判为"只裁掉角上的阴影三角（12px 时 123 px²、24px 时 494 px²）"。实际不是：niri 裁的是 `xdg_surface` 的 window geometry，而 GTK 的 CSD 阴影画在 geometry **之外**的边距里 —— 所以 CSD 自绘阴影是**整层消失**的（上下左右全没），这一点就写在 `clip-to-geometry` 的文档里（*“cut out any client-side window shadows”*）。

也就是说在开启合成器阴影之前，窗口是**完全没有任何阴影**的。现在由 niri 提供：

```kdl
shadow {
    on
    softness 32        // = MacTahoe 三层阴影里最大的 blur（0 12px 32px）
    spread 0           // = 三层模糊层的 spread 都是 0
    offset x=0 y=7     // = 三层偏移 3/7/12 按各自 alpha 加权的中值
    color "#00000059"   // ≈ 35%，三层在窗沿处叠加后的等效不透明度
}
```

推导过程写在 `modules/home-manager/gui/desktop/linux/niri/default.nix` 的注释里。三个要点：

- **不会叠成两层**。niri 文档：设了 `prefer-no-csd` 与/或 `geometry-corner-radius` 之后，*“These will also remove client-side shadows if the window draws any.”* 而且无论 GTK 是否响应 `prefer-no-csd`（保留 CSD / 放弃 CSD），结论都一致：要么自绘阴影被裁、合成器补上，要么本来就没有
- `draw-behind-window` 保持默认 `false`——文档说只有"niri 不知道 CSD 圆角"时才需要 `true`；我们给了 `geometry-corner-radius`，niri 自己知道圆角，也就不会在半透明窗口（磨砂玻璃的终端）里透出一圈暗影
- 阴影跟随 `geometry-corner-radius` 绘制（现为 8px），天然与窗口同心

仍可选的另一条路：改回字面 macOS 值 16，并按 concentricity 把上表里 ≥ 18px 的选择器用 `gtk.gtk{3,4}.extraCss` 一并下移。

### KDE 外观（仓库声明部分，2026-11-22）

启用 Plasma 的主机由 Plasma 同步旧版 GTK2 样式，Home Manager 继续管理 GTK3/4。
纯 Niri 主机的 GTK2 样式仍由 Home Manager 管理。

NixOS/HM 维护 niri 会话的完整外观；KDE Plasma 的外观也由仓库按 WhiteSur-kde
声明（`kdeglobals`、`kwinrc`、`kcminputrc`、`plasmarc` 仍由 KDE 运行时维护，
仓库只写下面这些键），因为系统设置里没有稳定的「一次配置」入口，或改完会被
运行时覆盖：

- 窗口外角：上游圆角的 `WhiteSur-opaque` 窗饰（`kwinrc` 写
  `library=org.kde.kwin.aurorae`、`theme=__aurorae__svg__WhiteSur-opaque`），
  KDE/Qt 窗口跟随主题的圆角、可见底边与原生投影，不再打直顶角 / 缩阴影补丁；
- 窗口按钮：`ButtonsOnLeft=`、`ButtonsOnRight=IAX`（最小化 / 最大化 / 关闭在右，
  左侧留空）；
- 配色方案：`plasma-apply-colorscheme WhiteSur`，整份 `[Colors:*]` 写入
  `kdeglobals`（只改 `ColorScheme` 名字不会生效：旧色值仍在）；
- Plasma 桌面主题：`plasma-apply-desktoptheme WhiteSur-alt`（面板、弹窗、小组件；
  面板布局不变）。上游 `WhiteSur` 是白字变体，`WhiteSur-alt` 才是配浅色面板的
  黑字变体；仓库用后者，避免系统菜单白字压白底（见 `docs/quirks.md`）；
- 应用风格：`kdeglobals [KDE] widgetStyle=kvantum`（上游的浅色 style key），
  Kvantum 的 kvconfig 主题为 `WhiteSur`（浅色 QPalette 命中
  `WhiteSur.kvconfig`）。仅 Plasma 会话；niri 仍走 Adwaita，见上表；
- 图标主题：`kdeglobals [Icons] Theme=WhiteSur-light`（与 GTK 侧同款，见上表；
  亮暗都固定浅色变体）；
- 启动画面：`ksplashrc` 写 `Engine=KSplashQML`、`Theme=com.github.vinceliuice.WhiteSur`，
  内容由系统级包 `whitesur-plasma-splash` 提供；
- 注销界面：Plasma 6.8 的 logout-greeter 读 `Plasma/Shell` 包而不是 LookAndFeel
  包，HM 在用户级复制 `plasma-desktop` 的完整 shell 包并换上 WhiteSur 的
  `contents/logout`，软链到 `~/.local/share/plasma/shells/org.kde.plasma.desktop`；
  WhiteSur 的 `Logout.qml` 没有深色背景（近白文字压在浅色模糊桌面上看不清），
  构建时补一层 `black`/0.62 遮罩（根因见 `docs/quirks.md`）；
- 光标主题：`kcminputrc` 的 `cursorTheme=Bibata-Modern-Ice`、`cursorSize=24`；
- 快速平铺间距：`kwin-tile-gaps.nix` 用 KWin 脚本把 quick tile 的 padding 设为 8
  （外缘 8、相邻合计 8，见 `docs/quirks.md`）。

主题包在构建时裁掉未声明的变体：只装 `WhiteSur-opaque` 窗饰（含 DPI 变体）、
`WhiteSur` 配色与 `WhiteSur-alt` 桌面主题（Kvantum 目录保留 `WhiteSur`
入口及其 Dark 档），系统设置里不会再出现 WhiteSur 的深色 / 默认白字 / sharp /
默认模糊窗饰变体。KDE 侧浅色名没有 `-light` 后缀；`WhiteSur-Light` 只用于 GTK。
SDDM 登录界面仍固定为深色 `WhiteSur-dark`。

写入方式是 rebuild 激活时逐键写入，**不在每次登录重写**。配色与桌面主题走 Plasma
官方 CLI：它们带 `QGuiApplication`，激活时没有显示服务器，故脚本设
`QT_QPA_PLATFORM=offscreen`，并把主题包的 `share` 补进 `XDG_DATA_DIRS`（激活环境
不保证有 HM profile）。代价：在系统设置里应用 Global Theme 会覆盖这些键，直到
下一次 rebuild 激活；应用风格、图标与光标对新启动的应用立即生效，已运行的应用
重启后生效。

此前为了让两个会话看起来一致而写入的其它 KDE 配置和全局环境变量已移除：

- `~/.config/plasma-workspace/env/` 下的 `50-xcursor-size.sh`、`60-xwayland-clients-scale.sh`、
  `70-gtk-csd.sh`（写 `XCURSOR_SIZE`、`kdeglobals` 的 `XwaylandClientsScale` 与 `GTK_CSD`）
  —— 已删除；
- 全局 `XCURSOR_THEME` / `XCURSOR_SIZE` 与 `QT_QPA_PLATFORMTHEME` —— 已从
  `environment.sessionVariables` / HM 的 environment.d 移除，改由 niri 的
  `environment` 段（`~/.config/niri-colors/environment.kdl`）只在 niri 会话内注入。

GTK 应用的圆角由 WhiteSur-GTK 自己决定；niri 的窗口圆角仍由
`geometry-corner-radius 8` 决定。窗饰的按钮形状、阴影与颜色由 WhiteSur 装饰主题
本身决定；其余 Plasma 面（面板布局、字体、壁纸）仍以系统设置为准。

### 窗口间距为何是 8px

窗口圆角是 8px（`windowrules.kdl` 的 `geometry-corner-radius`），间距若小于圆角的一半，相邻
两窗的圆角弧比自己半径还靠得近，缝隙看上去是"被掐住"而不是留白 —— 8 就是这条判据在圆角 8 下
的下限（原来 12 配的是 24）。

`gaps` 同时作用于内缝隙与外留白。想分开（如 Omarchy 的 `gaps_in 5` / `gaps_out 10`）用
`struts`（niri wiki: Layout#struts，**正值 = 外间隙**；负值是把窗口推出屏幕外那条路，方向相反），
但左右方向的 struts 会让侧边窗口"探头"（niri 文档明说），故未采用。

### 焦点环配色（当前用 niri 内置默认；下方是当年的中性色取舍）

原来这里是 3px 的 `#0088FF`（饱和强调色），视觉上显得抢眼。

**根本理由：Apple 从不把强调色放在窗口边界上。** macOS 用强调色标**控件**（按钮、输入框焦点、选中的列表行），窗口边界只靠中性发丝线（主题里就是 `rgba(255,255,255,.15)` 那一条，也是 Noctalia 调色板 `mOutline = #454545` 的来源）加阴影区分活动与否。所以那个 3px 饱和蓝边是整套改造里**唯一“不像 macOS”的地方** —— 它比任何别的元素都跳，正是因为它同时具备高饱和度和位置错误两个特点。

> **归属变更（2026-11-17）**：Noctalia 的 niri 模板已停用，`noctalia.kdl` 不再生成，
> 焦点环等装饰颜色改用 niri 内置默认（active `#7fc8ff` / inactive `#505050`）。
> 上面“用中性色而非强调色”的论证仍是当初的设计理由，但现在没有写死的取色；
> Nix 侧（`modules/home-manager/gui/desktop/linux/niri/default.nix`）只留结构项。
> 若想恢复中性发丝线，需要在该文件的 `mkLayout` 里显式加 `active-color` / `inactive-color`。

**宽度取 1**：niri 把逻辑像素按缩放取整到物理像素。宽度 1 在 desktop 的 1.5 倍下为 1.5 → 取整 2 物理；laptop 的 1.25 倍下为 1.25 → 取整 1 物理（更细，仍可见）。宽度 2 在 desktop 下是 3 物理像素，已明显粗于发丝线。取整表在 `modules/home-manager/gui/desktop/linux/niri/default.nix` 的 `mkLayout`（表只此一份）。

**为何不靠降不透明度来减重**：焦点环画在 8px 缝隙上，背景就是壁纸，而降不透明度在亮壁纸下会让它消失：

| 不透明度 | 压在暗壁纸 | 压在亮壁纸 |
|---|---|---|
| 100% | `#0088FF` | `#0088FF` |
| 60% | `#0E61AE` | `#66B8FF` |
| 45% | `#13528F` | `#8CC9FF` ← 亮度与壁纸几乎相同，**提示失效** |

所以减重只能靠**宽度和色相**。中性灰在两种壁纸上都立得住（暗壁纸 5.4:1、亮壁纸 2.9:1），而纯白在亮壁纸上会消失。当初选 `#999999` 的两个依据：它在 MacTahoe-Dark 的 `gtk-4.0/gtk.css` 里（出现 3 次），而 niri 自己（`default-config.kdl`）也把它当作 recent-windows 高亮框的默认中性色；调色板里的对应角色是 `mOutline`。

### 两处容易搞错的 niri 语义

改动这套配色时踩到过，记录避免重蹈：

- **`focus-ring.inactive-color` 在单显示器上永不可见**。焦点环只围绕每块显示器上的活动窗口，所以 inactive-color 只会在非焦点显示器上出现（niri wiki, Configuration: Layout）。它不是什么“非焦点窗口的描边”。
- **`overview.backdrop-color` 的 alpha 通道会被忽略**（niri wiki, Configuration: Miscellaneous），写成 `#242424cc` 与 `#242424` 等价。

## Qt：从 Adwaita 换成 Kvantum（2026-11-17 niri 停用；2026-11-22 Plasma 改用 WhiteSur）

> **现状**：`themes/default.nix` 的 `qt.style.name` 仍为 `null`，不导出全局
> `QT_STYLE_OVERRIDE=kvantum` —— 那个变量经 systemd 用户环境被所有会话继承，会让
> Kirigami/QML 应用（Spectacle 实测）渲成浅底浅字。`QT_QPA_PLATFORMTHEME=gtk3`
> 只在 niri 会话注入（2026-11-22 起；2026-12-03 由 adwaita 改为 gtk3——
> adwaita-qt 只有 QStyle 插件，Qt 找不到 platformtheme 会回退 9pt 字体）。Plasma 侧改为 `kdeglobals [KDE]
> widgetStyle=kvantum` + WhiteSur 主题（配色为 WhiteSur、桌面主题为黑字版
> WhiteSur-alt，调色板一致，不再触发当年的白底问题）；kvconfig 由 `theme-apply`
> 写 `WhiteSur`。
> 根因与移除条件见 `docs/quirks.md`。
>
> 下面这段是当年 niri 侧换 QStyle 的设计记录，工程细节（主题包落位、Kvantum
> 的 `TDark` 解析规则）对现在的 Plasma 用法同样成立。

**问题**：Qt 侧原先用 `adwaita-dark`（Fedora 的 Adwaita Qt 移植）。Adwaita 是另一套设计语言——控件形状、按钮、输入框都与 MacTahoe 无关，而本机有 VLC（UI 面积最大）、Telegram、qView、fcitx5 配置工具四个 Qt 应用，它们的菜单 / 对话框 / 工具条会明显“不像这个桌面”。

**方案**：Kvantum（SVG 驱动的 Qt 样式引擎）+ `vinceliuice/MacTahoe-kde` 的 Kvantum 组件——**与 GTK 侧的 MacTahoe 是同一个上游作者**，本来就是配套的。

当时自打包为 `pkgs/mactahoe-kvantum`（该包已于 2026-12-06 删除，Qt 侧现由 WhiteSur 的 Kvantum 组件接管），只取上游的 Kvantum 部分（plasma / aurorae / look-and-feel 面向 Plasma 桌面，与本机无关，装进来只增大闭包）。三处工程细节：

1. **主题包进 `home.packages`，不用 `qt.kvantum.themes`。** 后者会把 `~/.config/Kvantum` 整个做成指向 store 的软链，而 `kvantum.kvconfig` 又要写在同一目录下，两者会打架。装进 profile 后落在 `XDG_DATA_DIRS`，Kvantum 同样会在那里搜主题（上游自己的 `install.sh` 就是装到 `share/Kvantum`）。

2. **主题名取 `MacTahoeDark` 而不是 `MacTahoe`。** Kvantum 选浅色还是深色取决于应用的 QPalette 明暗，而非 Plasma 会话下这个值来自平台主题，并不可靠。上游目录里浅深两态并存（`MacTahoe.kvconfig` / `MacTahoeDark.kvconfig`），Kvantum 的规则是“主题 T → `T.kvconfig`；若应用偏暗且存在 `TDark.kvconfig` 则改用它”——所以把深色那一对单独命名为主题 `MacTahoeDark` 后，选中它必然命中深色档（它要去找的 `MacTahoeDarkDark.kvconfig` 并不存在）。这里固定深色只用于绕开非 Plasma 会话下不可靠的 QPalette 判断（当前仓库整体是亮色）。

3. **强调色对齐壳层。** 上游 kvconfig 用 `#a0b4f8`（浅紫蓝）作 highlight，而同一个作者的 GTK 主题用的是 `#0088FF`——同源却不同色。打包时把 highlight / inactive.highlight / link 统一到 `#0088FF`，与 GTK、Noctalia 的 `mPrimary` 一致（
   焦点环是例外，它故意不用强调色，见上文）。

**`platformTheme` 保持 `adwaita` 不动**：Wayland 下 Qt 的窗口装饰由平台主题提供，与控件样式是两回事；换掉它会让自绘标题栏消失（`env.nix` 里就是为此才恢复 Qt 自绘）。最初的理解是“控件 = Kvantum/MacTahoe，标题栏 = QAdwaitaDecorations”——但见下一段的实测修正。

> 后续实测修正：niri 开了 `prefer-no-csd` 之后 Qt 6 根本不画标题栏（Qt 显式请求 server-side decoration，
> 见下面「窗口按钮布局」一节），所以 QAdwaitaDecorations 在这台机器上其实没有被用到。

**未验证的一点**：MacTahoeDark 的底色 / 文字本来就与 MacTahoe-Dark 的 GTK 值一致（`window.color=#242424`、`text.color=#dedede`、`tooltip.base.color=#333333`，可直接 grep 自打包产物复核），但 Kvantum 的实际渲染要打开 VLC 或 Telegram 看一眼才算数。

## 窗口按钮布局：为什么红绿灯不能全局

按钮布局只有一个真源：`variants.nix` 的 `buttonLayout = ":minimize,maximize,close"`。它被
写成 dconf 的 `org.gnome.desktop.wm.preferences button-layout`（GTK3/GTK4 ini、`theme-apply`
的 `gsettings` 都跟着它走），是左侧留空、三个按钮全在右侧、**关闭在最右**。

**红绿灯（macOS 三色圆钮）无法全局化**——这是实测结论，不是取舍：

| 框架 | 按钮由谁画 | 能否红绿灯 |
|---|---|---|
| GTK3 / GTK4 / libadwaita | GTK 主题的 CSD（`button.titlebutton`） | ✅ WhiteSur 直接给 PNG 三色灯 |
| mpv | uosc 自绘（`TopBar.lua`） | ✅ 按 MacTahoe SVG 的颜色/几何画圆 |
| Chromium / Brave / Electron | 各自的 `views` 绘制 | ❌ 只有单色符号（`– □ ×`），顺序跟随 dlopen 的 GTK 布局 |
| Qt6（Telegram / qView / VLC…） | Qt 自己 | ❌ **在 niri + `prefer-no-csd` 下根本不画标题栏** |

Qt 那条是硬伤：`QWaylandXdgSurface::Toplevel::requestWindowFlags` 会显式调用
`requestMode(mode_server_side)`，而 niri 永远不画 SSD、客户端又据此抑制 CSD，结果就是无边框。
Qt 侧唯一的红绿灯方案是第三方 `whitesur-qt-decoration` 插件（未打包、私有 Qt ABI，Qt 升级即静默失效），
故不采用；Qt 自带装饰插件（`libbradient`、`libqadwaitadecorations`）也只画单色符号。

**因此全局统一的基准取“位置 + 顺序”，而不是“画法”**：右侧、左起 最小化 → 最大化 → 关闭。
GTK 主题因此渲染成 黄-绿-红（红=关闭仍在最右），Chromium/Qt 渲染成 `– □ ×`——位置和顺序一致，
视觉风格随框架。若哪天要“看起来更像 macOS”，唯一的全局办法是把 GTK 那三个 PNG 换成单色符号
（已验证可用 CSS 覆盖成平面 `– □ ×`），代价是失去红绿灯。


## 双层配色模型

壳层与工作区分属两套家族，这是**刻意的**，不是遗漏：

| 层 | 家族 | 元 |
|---|---|---|
| 壳层：niri 装饰 + GTK + Qt + Noctalia bar | macOS 中性灰 + 单一强调色 `#0088FF` | WhiteSur 的 `gtk-4.0/gtk.css` |
| 工作区：终端 + 编辑器 + shell + 文件管理器 + 系统监控 | 暗 Catppuccin Frappe / 亮 Catppuccin Latte | **Noctalia 调色板的 `terminal` 色槽**；Neovim 同源，eza / fish 跟随终端 ANSI 16 色（btop / yazi 用各自默认主题）。例外：fastfetch 保留一套固定冷蓝色阶（见「fastfetch」一节） |

> 工作区一族的终端配色仍由 Noctalia 的 `terminal` 色槽同源供给：暗色块 Frappe、亮色块 Latte，
> 亮暗切换时随之切换。Noctalia 模板渲染已于 2026-11-17 停用，色槽现只供终端调色板与终端相关配色；
> btop/yazi 各自用自带默认主题，eza/fish 跟随终端 ANSI 16 色，nvim/tmux/fastfetch 随终端或自行跟随。
> **ghostty 是例外**：固定用内置的 `Catppuccin Frappe`（值就是 `dark.terminal` 那份），
> 不参与亮暗切换 —— 见 `docs/ghostty.md`。
> **亮色块必须显式填 `terminal`**：Noctalia 在色块缺 `terminal` 时自行推导，实测推导把绿色槽给成了蓝色
> （`mactahoe` 只填 `dark.terminal` 时，亮色渲染出 `palette2 = #0076df`）。

**“选中 / 活动”的归属**（这是决定，不是默认）：壳层的蓝只标**壳层控件**（按钮、输入框焦点、niri 标签指示器）；工作区里“选中”一律用 Catppuccin 的强调色 **mauve** —— 终端选区与编辑器同源。终端光标是唯一例外，保持 rosewater（Catppuccin 对终端光标的约定，光标不是“选中”）。理由：终端选区与光标会**同屏出现**，rosewater 与 mauve 一暖粉一冷紫，分属两套会让它们看着来自不同系统。

选这个组合的理由：一是 GTK / SDDM / 自打包主题已经全部是 WhiteSur 风格、图标同为 WhiteSur-light，二是“macOS 壳 + 低饱和冷调工作区”比单纯的全局 Catppuccin 更有辨识度。

**定调：以应用层为主体。** bar 应当退到背景里，而不是与窗口争主体。这条决定了下面 Noctalia 一节的取舍。

### fastfetch：Arch logo 与无框信息

细节全在 `assets/fastfetch/nixos-01.jsonc` 的注释里，几个结论：

- **logo 用 fastfetch 内置的 Arch 字符图（`type: "builtin"`，`source: "arch"`）。**
  内置 logo 使用 ANSI cyan（跟随终端调色板），tmux / SSH / 管道等环境表现一致。
  尺寸 37 列 × 19 行，`padding` 只影响排版（当前顶部空 2 行、左侧空 3 列）；
  备选 `arch2` / `arch3` / `arch_small`。
- **那 10 个常量是冷色明度渐变，不是彩虹。** 它们给约 30 个键名标签供色；色值沿用
  仓库原有的深蓝 → 浅蓝冷色阶，不再由 logo 推导。暗色 `{$1}` 4.53:1、`{$10}` 5.88:1；
  亮色只翻亮度方向，端点 4.79:1 / 6.19:1，10 阶全部达到 AA。
- **右侧只留字段。** 已删除 Fastfetch 版本行、分组标题、分组横线、条目树形线
  `├` / `└` 和底部装饰；字段只保留图标、键名与值。
- **输出前后各留两行空行。** 前置两行由 `logo.padding.top` 和起始的两个 `break`
  一起生成；末尾用 3 个 `break` 抵消 fastfetch 吃掉的最后一个换行，视觉上同样是两行。
- **宽度预算 ≲ 96 列**（半屏终端），实测最长 **96 列**（OpenGL 行）。量法：
  `fastfetch --pipe -c assets/fastfetch/nixos-01.jsonc` 后取最长行。内置字符 logo
  在管道里也照常渲染，量到的就是真实宽度。
  信息头（键名）改成中文，按显示宽度手工补空格到 8 列 —— fastfetch 不会自己对齐 CJK。
  用量相关的三行（memory / swap / 两块 disk）统一成 `已用 / 总量 (百分比)`，**没有进度条**：
  memory / swap 的 `percent` 覆盖块直接删掉（阈值本来就只作用于进度条），disk 用
  `{size-percentage}` 把百分比内联进 `format`。还想更窄只剩两个杠杆：去掉
  `Font` / `Vulkan` / `OpenGL` / `BT Radio` 几行、把 logo 换窄一档。

## Noctalia：Nix 默认值与 GUI 状态

这是最容易误解的一块，先讲清机制。

```
programs.noctalia.settings  →  ~/.config/noctalia/config.toml      ← Nix 管理
                                        ↓  被运行时覆盖
GUI 里的任何改动            →  ~/.local/state/noctalia/settings.toml ← 真实状态，Nix 管不到
```

模块自己的文档写着（`nix/home-module.nix`）：

> *“Default settings for noctalia … **Note: these settings can still be overwritten at runtime via the settings menu.**”*

所以 Nix 里的 `settings` **只是出厂默认值**。实测对账：

| 键 | 仓库里声明的 | 实际生效的 |
|---|---|---|
| `theme.builtin` | `Catppuccin` | —（已删，见下） |
| `audio.enable_sounds` | `false` | **`true`** —— 出厂默认被 GUI 推翻（见下） |
| `audio.enable_overdrive` | `true` | 在 settings.toml 里 → 以 GUI 为准 |
| `brightness.enable_ddcutil` | laptop 上 `false` | desktop 实测 `true`（laptop 需单独核） |
| `shell.font_family` | `PingFang SC` | 不在 settings.toml → **生效** ✅ |
| `bar.default.background_opacity` / `start` / `center` / `end` | `0.30` / 三处控件清单 | state 里有旧值 → **遮蔽**，要删一次才生效 |

audio 那组里 `sound_volume` / `volume_change_sound` / `notification_sound` 已删：它们服务的功能被
`enable_sounds = false` 关掉，留着就是服务死功能的旋钮（以后开音效时 GUI 会自己写回去）。

**职责划分（这是决定，不是妥协）**：

- **调色板归 Nix**：`programs.noctalia.customPalettes.mactahoe` 写 `~/.config/noctalia/palettes/mactahoe.json`，配合 `theme.source = "custom"`。这是唯一能在版本控制里钉死“MacTahoe 中性灰 + `#0088FF`”的入口
- **模板声明（`theme.templates`）归 Nix**：已在 2026-11-17 清空（`builtin_ids` / `community_ids` 都是 `[]`），不再渲染应用主题。⚠️ 同 `bar.default` 的坑 —— 运行时 `settings.toml` 里若仍有 `[theme.templates]` 段会**整体覆盖**这里，需把那段删一次再 `noctalia msg config-reload`
- **bar 布局的四项归 Nix**：`bar.default` 的 `background_opacity` / `start` / `center` / `end` —— 它们没有密钥，可以声明式
- **bar 的逐屏开关归 Nix**：`[bar.default.monitor.*]` 表，见下节
- **bar 其余键与插件配置归 GUI**：前者是 `capsule` / `enabled` / `margin_edge` 这类外观键，后者在 `settings.toml` 里且包含明文 API key（`[plugin_settings."coder/deepseek_usage"]` 的 `api_key`）。托管插件配置等于把密钥写进全局可读的 store，与当初 WinApps RDP 密码做到一半的判断一个道理，所以不做
- 因此 `theme.source` 即使写在 Nix 里，**首次也需在 GUI 选一次**，或跑：

  ```bash
  noctalia msg color-scheme-set custom mactahoe
  noctalia msg color-scheme-get        # 应回：custom mactahoe
  ```

  若调色板文件有问题，noctalia 会在日志里报 `custom palette 'mactahoe' not found or invalid; falling back to builtin`。

### bar：按显示器开关（归 Nix）

**Noctalia 的 bar 默认每块连着的屏都生成一份实例**（上游 Bar 文档原文："Each bar is
spawned on every connected monitor"），逐屏的唯一开关是 `[bar.<name>.monitor.<match>]`
的 `enabled = false`。desktop 换屏后两块外接屏上各有一条 bar，而状态栏只需要留在
4K 主力屏（DP-2）——24" 的 DP-3 要没有。

做法与仓库其它“主机事实”一致：**主机声明，共享模块只做生成器**。

| 位置 | 内容 |
|---|---|
| `hosts/desktop/default.nix` | DP-3 那条写 `bar = false`（选项定义在 `modules/nixos/desktop/default.nix` 的 `mySystem.desktop.monitors` 子模块，默认 `true`） |
| `modules/home-manager/gui/desktop/linux/niri/noctalia.nix` | 由 `mySystem.desktop.monitors` 里 `bar = false` 的输出生成 `[bar.default.monitor.<输出名>] match = "<输出名>" enabled = false` |

`match` 用输出连接名原样匹配（上游 `outputMatchesSelector` 先比 connector name，
再在描述/make/model/serial 里做整词匹配），所以 `DP-3` 精确命中自己，不会被 DP-2
的描述误伤。

**为什么这张表没被运行时 state 遮蔽**：Noctalia 合并 `~/.config/noctalia/config.toml`
（Nix 管）与 `~/.local/state/noctalia/settings.toml`（GUI 管）时是**逐键深合并**——表与表
按键递归合并，标量与数组才整体替换。运行时 state 的 `[bar.default]` 只有标量键，没有
`monitor` 子表，故 Nix 这张嵌套表原样保留。反过来，若在 GUI 里改了 bar 的逐屏设置，
GUI 会把自己的 `[bar.default.monitor.*]` 写进 state，那时起就以 GUI 为准（同「bar 其余键
归 GUI」的规则）。

生效路径：rebuild 后 `~/.config/noctalia/config.toml` 带上该表；Noctalia 盯着配置目录，
一般会自动 reload，必要时 `noctalia msg config-reload`。

### 调色板取值为何不用社区方案 ADW

社区调色板 ADW 的 `mSurface` 恰好也是 `#242424`，但其余色槽映射有误，故重做：

| 色槽 | ADW | 问题 | 本仓库取值 |
|---|---|---|---|
| `mOnSurfaceVariant` | `#ffffff` | 与 `mOnSurface` 相同 → **没有文字层级** | `#afafaf`（MacTahoe 次级前景） |
| `mSecondary` | `#1b467c` | 暗海军蓝，在 `#242424` 上几乎看不见 | `#2e7cf7`（同族第二蓝） |
| `mTertiary` | `#ffffff` | 纯白当强调色，且与文字色重复 | `#4dacff`（同族亮蓝） |
| `mPrimary` | `#3584e4` | GNOME 蓝，不是壳层强调色 | `#0088ff` |
| `mHover` | `#3584e4` | 饱和强调色当悬浮底色（文档约定是柔和提亮） | `#3d3d3d`（唯一插值项） |
| `mSurfaceVariant` | `#1e1e1e` | 比主面更暗，层叠方向反了 | `#333333` |
| `mOnSurface` | `#ffffff` | 比 MacTahoe 的 `#dedede` 刺眼 | `#dedede` |
| `mOutline` | `#3d3846` | 紫调灰，与中性壳层不同族 | `#454545`（= MacTahoe 的 `rgba(255,255,255,.15)` 发丝边合成值） |

### 终端色槽（`terminal`）

调色板的每个色块还带一个 `terminal` 子表（16 色 + 前景/背景/光标/选区），供 Noctalia 的终端调色板 /
终端相关配色使用（模板渲染已于 2026-11-17 停用）。暗色块 = Catppuccin **Frappe**，
亮色块 = Catppuccin **Latte**，语义槽位对齐
暗色那份（详见「双层配色模型」）：`foreground = text`、`cursor = rosewater`、选区 = `mauve`。
**两个色块都必须显式填**，理由见「双层配色模型」的说明（缺了会被推导成错色相）。

### bar 收敛（GUI 侧执行，一次性步骤）

收敛前 19 个控件、`background_opacity = 0.80`；现在是 8 个控件、`0.30`。以应用层为主体后应当退到背景，但不是退回隐形。

**透明度取 0.30（原为 0.80）。** 合成永远是“`opacity` × 底色 + (1−`opacity`) × 模糊后的壁纸”。0.30 是按曾纳管的两张默认壁纸（现已移除）的屏顶 5% 均值校准的：两张下 bar 文字（`#DEDEDE`）对比度都过 AA，同时还是玻璃而不是板子。默认集移除后壁纸回归自由变量——取到近纯白壁纸时对比度会掉到 AA 以下，这是有意的取舍；追求极致可读可在 GUI 里把 opacity 调高。

（终端 `opacity 0.80` 维持不变：按当前壁纸最亮 5% 区域（模糊 + saturation 1.10 只会更亮，即最坏情况）实测 `#DFD0CD` 计，0.80 是 4.94:1（过 AA），0.85 是 5.59:1。表在 `frosted-glass.kdl`。）

控件 19 → 8：

| 位置 | 现状 | 留 | 理由 |
|---|---|---|---|
| `end`（12 → 6） | launcher, deepseek_usage, activity, cat, tray, clipboard, notifications, bluetooth, brightness, volume, theme_mode, session | tray, clipboard, notifications, volume, brightness, session | 两个第三方信息流（DeepSeek 用量、GitHub 动态）与猫占的是最右端的视觉焦点 |
| `center`（4 → 1） | capsule(media+audio_visualizer), date, todo, notes | date | 音频可视化 + 待办/便签属于“盯着看”的内容，与应用层争焦 |
| `start`（3 → 1） | workspaces, keymap, w-engine | workspaces | 键盘布局切换很少用 |
| `widget.cat.rave_mode` | `true` | `false` | 动画在静止的壳层里是持续噪音；只能在 GUI 里关，原因见下方执行方式 |

**执行方式**：四项（`bar.default` 的 `background_opacity`/`start`/`center`/`end`）已声明在 `programs.noctalia.settings` —— 它们没有密钥，可以纳管。但运行时状态优先，已有 state 的主机要把 state 里那四行删一次才会生效，见 `docs/manager.md` 的「装机后的一次性步骤」。bar 其余的键（`capsule` / `enabled` / `margin_edge` …）仍归 GUI；表里的 `rave_mode` 也是 GUI 侧关（小部件的 id/type 归 GUI，只声明子键会被 validate 判为 “unrecognized widget type”）。

### 壁纸：**有意不纳管**

壁纸不写进 Nix，保持手动更换（Noctalia 面板或 `Mod+Ctrl+W`）。这是明确的决定，不是遗漏：

- 模糊与半透明的观感直接吃壁纸，而壁纸是要经常换的，纳管反而碍事
- 因此壁纸**不入 git**，`assets/` 下没有 `wallpapers/` 目录
- 选壁纸的准则（配合 `saturation 1.10`）：大面积暗部、低彩度、少高频细节。`~/Pictures/wallpaper/` 里那些高彩度插画会被模糊 + 饱和度放大成“打翻的调色盘”

### 不认领的三个面（写下来的决定）

有些像素不属于这套设计语言。逐一查明后**明确不认领**，免得以后重复怀疑：

- **锁屏**：已经一致，无需配置。Noctalia 的 `settings.toml` 里**没有** `[lockscreen]` 段，即全默认：`wallpaper = ""`（跟随桌面壁纸）、`blur_intensity 0.5`、`tint_intensity 0.3`。锁屏上的部件位置（登录框等）归 GUI，存在 `lockscreen_widgets` 里。
- **niri 自绘的浮层**（快捷键 overlay、截图 UI、退出确认对话框）：**配不了**。实测 `hotkey-overlay {}` / `screenshot-ui {}` / `ui {}` 三个节点都被 `niri validate` 拒绝——niri 的配置里没有给它们的颜色入口。它们的观感是 niri 自己的，改不了，也不必惦记。
- **Windows / RemoteApp 窗口与 Steam 的内部 UI**：只有**外框**是我们的—— 8px 圆角与合成器阴影由 niri 统一绘制，所以它们与其它窗口的框架一致；窗口内部的标题栏、配色、控件全是它们自己的。这是“覆盖不了”，不是“没覆盖”。

（第四个面——SDDM 登录界面——是**认领**的：外观由自打包 `whitesur-sddm-theme` 主题 + `CursorTheme` 声明在 `modules/nixos/desktop/sddm.nix`，与桌面会话共用 WhiteSur 色系。）

## 相关命令
```bash
# 查看系统级主题
ls /run/current-system/sw/share/themes/

# 光标主题目录（XWayland 应用）
ls ~/.local/share/icons/

# Noctalia 实际在用的调色板、以及调色板载入失败时的回退日志
noctalia msg color-scheme-get
grep -i "falling back to builtin" ~/.cache/noctalia/noctalia.log

# 校验 noctalia 配置（不依赖运行实例）
noctalia config validate ~/.config/noctalia/config.toml
```
