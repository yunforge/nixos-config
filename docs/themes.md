# 主题与外观

桌面亮/暗的真源是 Noctalia 的 theme mode：Nix 默认 `light`，运行时值在
`~/.local/state/noctalia/settings.toml`。切换入口是状态栏主题图标或
`noctalia msg theme-mode-toggle`；登录时 `theme-apply` 会按当前模式应用一次。

## 配置分布

| 文件 | 职责 |
|------|------|
| `modules/home-manager/gui/desktop/linux/niri/noctalia.nix` | Noctalia 调色板、bar 默认布局、逐屏 bar 开关、截图设置 |
| `modules/home-manager/gui/desktop/linux/themes/default.nix` | GTK/Qt 初始值（亮色）与主题包 |
| `modules/home-manager/gui/desktop/linux/themes/variants.nix` | `theme-apply`：按 Noctalia 模式翻软链、写 dconf |
| `modules/home-manager/gui/desktop/linux/niri/default.nix` | 生成 `niri-colors/{layout,overview,environment}.kdl` 与 `niri-outputs/outputs.kdl` |
| `modules/home-manager/gui/desktop/linux/niri/config/` | 通过 `~/.config/niri` 软链到仓库的可编辑配置；`noctalia.kdl` 是可选运行时文件，仓库不提供、被 `.gitignore` 忽略，HM 默认模板为空；存在时由 `config.kdl` optional include，覆盖焦点环、边框、标签指示器、插入提示与最近窗口高亮 |

## 亮/暗切换

`theme-apply` 只负责 Noctalia 不直接接管的几个面：

| 面 | 行为 |
|------|------|
| GTK3 / GTK4 / Qt | 把 `gtk-3.0/settings.ini`、`gtk-4.0/settings.ini`、`Kvantum/kvantum.kvconfig` 软链到 `~/.config/theme-variants/` 里当前模式的变体 |
| dconf | 写 `color-scheme` / `gtk-theme` / `icon-theme` / 窗口按钮位置，供 libadwaita、Electron 与 XDG 设置门户读取 |
| niri 概览底色 | 翻 `~/.config/niri-colors/overview.kdl` 软链（暗 `#242424` / 亮 `#FFFFFF`） |
| GTK4 主题本体 | 模式无关的单一 `gtk-4.0/gtk.css`，亮色整份放在 `@media (prefers-color-scheme: light)` 里，不随切换换文件 |
| fastfetch / nvim | 通过 `myHome.appearance.switchTargets` 翻各自的变体或 `mode.lua` |

`theme-apply` 在登录时运行一次，之后由 path 单元监听 `~/.local/state/noctalia`
目录（Noctalia 保存 state 使用 temp+rename，监听文件会漏事件）。运行时先读
state 里的 `[theme] mode`，没有才回退到 `~/.config/noctalia/config.toml` 的 Nix 默认值。

## Noctalia 模板与应用主题

`noctalia.nix` 中 `theme.templates` 的 `builtin_ids` / `community_ids` 都是空列表，
但运行时 `~/.local/state/noctalia/settings.toml` 里的 `[theme.templates]` 段会**整体覆盖**
Nix 值。因此这里只声明“Nix 默认不渲染应用主题”，不能假定所有机器上的模板都已停用；
若运行时仍有该段，先删掉它再执行 `noctalia msg config-reload`。

模板为空时，各面按自身配置显示：

| 面 | 行为 |
|------|------|
| eza / fish | 跟随终端 ANSI 16 色 |
| btop | 自带 `Default` 主题（`theme_background = false`） |
| yazi | 自带默认 flavor（未配置 `theme.flavor`） |
| niri 装饰 | niri 内置默认色 |
| nvim | 按 `theme-variants/nvim/mode.lua` 设置 `background`，catppuccin `flavour="auto"` |
| fastfetch | 由 `theme-apply` 翻亮/暗两份 jsonc；logo 为内置 Arch 字符图 |
| tmux | 全部使用 ANSI 颜色名，跟随终端 |
| ghostty | 固定内置 `Catppuccin Frappe`，不随亮/暗切换 |
| bat | `theme = "auto"`，按终端背景在 `Catppuccin Frappe` / `Latte` 间选择 |

## 主题栈

| 面 | 当前取值 | 说明 |
|------|----------|------|
| GTK3 / GTK4 | `WhiteSur-Dark` / `WhiteSur-Light` | 来自 `whitesur-gtk-theme`；亮暗由 `theme-apply` 切换 |
| 图标 | `WhiteSur-light` | 亮暗都固定浅色变体；GTK 写 dconf，KDE 写 `kdeglobals` |
| 光标 | `Bibata-Modern-Ice`，24 逻辑像素 | 名字来自 `myLib.theme.cursor`；Niri 从 `config/visual/cursor.kdl` 导出，XWayland 光标由 Niri 按输出缩放 |
| Qt（niri） | `QT_QPA_PLATFORMTHEME=gtk3` | 仅 niri 会话注入；读取 GTK 的 PingFang SC 12pt 与 WhiteSur 图标。不要改成 adwaita：nixpkgs 的 adwaita-qt 只有 QStyle，Qt 会回退 9pt 默认字体 |
| Qt（Plasma） | Kvantum + `WhiteSur` | `kde-appearance.nix` 写 `widgetStyle=kvantum`；全局 `qt.style.name = null`，不导出 `QT_STYLE_OVERRIDE` |
| SDDM | `WhiteSur-dark` | Wayland greeter；主题与 QML 依赖见 `modules/nixos/desktop/sddm.nix` |
| Noctalia Shell | 自定义调色板 `mactahoe` | 只影响 bar/面板；界面字体 PingFang SC |
| niri 装饰 | niri 内置默认色 | `layout.kdl` 负责结构与固定工作区底色 |
| niri 工作区底色 | 固定 `#242424` | 由 `layout.kdl` 写死（`shell.backdrop`），不随亮暗切换 |
| niri 概览 | 暗 `#242424` / 亮 `#FFFFFF` | 由 `theme-apply` 翻 `overview.kdl` |

### 字体

- 界面：PingFang SC 苹方（12pt；`pkgs/pingfang-sc`，家族名常量 `myLib.theme.fontSans`）
- 中文衬线阅读：LXGW WenKai
- 代码 / 终端：Maple Mono Normal NL NF（CN，`-unhinted` 构建）
- 中文回退：PingFang SC 缺字 → Noto Sans CJK SC；等宽 → LXGW WenKai Mono → Noto Sans Mono CJK SC

系统 fontconfig（`modules/nixos/core/locale.nix`）使用灰度抗锯齿，关闭 hinting 和次像素渲染。
启用 Niri 的主机通过 `themes/default.nix` 将相同设置写入用户级 dconf，所有桌面会话共享。

## Niri 视觉

- 窗口间距 8px，窗口圆角 8px（`windowrules.kdl` 的 `geometry-corner-radius`），禁用边框
- 单列工作区自动居中；`Mod+Alt+F` 可把单列铺满
- 焦点环 1px；默认用 niri 内置色
- 标签指示器在列右侧，宽 3px、圆角 2px，仅列进入 tabbed 模式（`Mod+W`）时出现
- 概览缩放 0.50；最近窗口高亮框圆角 8px
- 模糊 `passes 4 / offset 5.0 / saturation 1.10`；Ghostty `opacity 0.80`
- 窗口阴影由合成器绘制：`softness 32`、`spread 0`、`offset y=7`、`color "#00000059"`
- 窗口打开 / 关闭动画 220ms / 180ms，scale 0.96→1.0 + 淡入

装饰颜色默认用 niri 内置值；间距、焦点环宽度、阴影等结构项改
`niri/default.nix` 的 `mkLayout`。

## KDE 外观

启用 Plasma 的主机由 `kde-appearance.nix` 在 rebuild 激活时写入以下外观：

- 窗饰：`WhiteSur-opaque`（KWin `org.kde.kwin.aurorae`），四角直角（仓库修补
  `decoration.svg` 去掉上游圆角）、可见底边与原生投影
- GTK 窗口（CSD）：`themes/square-corners.css` 把 WhiteSur-GTK 的窗口圆角覆盖为
  直角（菜单与提示气泡保留圆角）；文件不能使用 `!important`（GTK CSS 不支持，
  会被解析器丢弃）。Plasma 主机另将同一文件部署到 `~/.config/gtk-3.0/`，激活时
  向用户 `gtk-3.0/gtk.css` 末尾幂等追加 `@import "square-corners.css";`（原内容
  保留、不跟随符号链接）——Zen、Zotero 实测只改主题包 CSS 无法覆盖其自绘上角，
  追加后才四角全直角
- 窗口按钮：`ButtonsOnLeft=`、`ButtonsOnRight=IAX`（最小化 / 最大化 / 关闭在右）
- 配色：`plasma-apply-colorscheme WhiteSur`；桌面主题：`plasma-apply-desktoptheme WhiteSur-alt`（黑字浅色变体）
- 应用风格：`kdeglobals [KDE] widgetStyle=kvantum`，Kvantum 主题 `WhiteSur`；
  仓库打包时关闭窗口半透明与窗口背景模糊（保留菜单/弹窗模糊），避免系统设置
  底部按钮栏露出毛玻璃（见 `docs/quirks.md`）
- 图标 / 光标：`WhiteSur-light`、`Bibata-Modern-Ice` 24
- 启动画面：`whitesur-plasma-splash`；注销界面：仓库修补过遮罩的 WhiteSur shell 包
- 快速平铺间距：`kwin-tile-gaps.nix` 设为 8px（外缘 8，相邻合计 8）

这些键在 rebuild 激活时写入，不在每次登录重写；在系统设置里应用 Global Theme
会覆盖它们，直到下一次 rebuild。面板布局、壁纸等仍归 Plasma 系统设置。

## Noctalia 调色板与 bar

调色板 `customPalettes.mactahoe` 写在 Nix 中，生成
`~/.config/noctalia/palettes/mactahoe.json`；暗色用 MacTahoe 中性灰 + `#0088FF`，
亮色用对应的浅色值。两个色块都显式包含 Catppuccin `terminal` 色槽（暗 Frappe、
亮 Latte），供终端调色板与终端相关配色使用。

bar 只有在 `programs.noctalia.settings` 里声明的几项归 Nix：

- `background_opacity = 0.30`
- `start = [ "workspaces" ]`
- `center = [ "date" ]`
- `end = [ "tray" "clipboard" "notifications" "volume" "brightness" "session" ]`
- `[bar.default.monitor.<输出>]`：主机 `mySystem.desktop.monitors` 中 `bar = false`
  的输出关闭状态栏（desktop 的 DP-1、DP-3）

bar 的其余外观键与插件配置归 GUI；运行时 state 会覆盖同名键。首次让上述默认值生效，
可删掉 state 里的对应键后 `noctalia msg config-reload`。调色板若未生效，执行：

```bash
noctalia msg color-scheme-set custom mactahoe
noctalia msg color-scheme-get
```

壁纸不入 git、不由 Nix 管理，用 Noctalia 面板或 `Mod+Ctrl+W` 手动更换。
Nix 设 `wallpaper.transition_on_startup = false` 关闭启动过渡，保留手动切换动画；
运行时 state 的同名键会覆盖，若已为 `true`，执行
`noctalia msg config-set wallpaper.transition_on_startup false`。

niri 自绘的浮层（快捷键提示、截图 UI、退出确认）没有配色入口；锁屏默认跟随桌面壁纸；
Windows / Steam 等应用内部 UI 不归仓库管理。

## 窗口按钮

窗口按钮布局只在 `variants.nix` 的 `buttonLayout` 声明：
`:minimize,maximize,close`，即左侧留空、右侧依次为最小化 / 最大化 / 关闭，关闭在最右。
它写入 dconf 与 GTK `settings.ini`，Chromium/Electron 与 Qt（经 XDG 设置门户）都跟随。
不同框架画出的按钮样式不同，仓库只统一位置与顺序。

## 相关命令

```bash
# 当前调色板与载入失败回退日志
noctalia msg color-scheme-get
grep -i "falling back to builtin" ~/.cache/noctalia/noctalia.log

# 校验 noctalia 配置
noctalia config validate ~/.config/noctalia/config.toml

# 光标主题目录（XWayland 应用）
ls ~/.local/share/icons/
```
