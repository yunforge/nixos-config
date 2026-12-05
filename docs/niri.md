# Niri 快捷键

desktop 已启用 Niri（`hosts/desktop/default.nix` 的 `desktop.niri.enable = true`），
laptop 仍使用 KDE Plasma。显式开启某台主机的 `mySystem.desktop.niri.enable` 后，
SDDM 会提供 Niri 会话，Home Manager 会重新部署对应配置，flake check 也会校验该主机的 Niri 配置。

Niri 配置分两半，`Mod` = `Super`（Windows 键）：

- `~/.config/niri` 软链接到 `mySystem.configDir` 下的 `modules/home-manager/gui/desktop/linux/niri/config/`，多数快捷键、窗口规则、输入与视觉参数改完即可重载。
- `modules/home-manager/gui/desktop/linux/niri/default.nix` 中以 KDL 字符串生成、部署到 `~/.config/niri-colors/{layout,overview,environment}.kdl` 与 `~/.config/niri-outputs/outputs.kdl`：壳层配色、概览背景、显示器配置、niri 会话的 Qt 平台主题，以及 **`Mod` + `Tab` 系列窗口切换绑定**（在 `overview.kdl` 的 `recent-windows.binds` 里，**不在 `config/binds/`**）。Niri 从 `config/visual/cursor.kdl` 导出光标主题和逻辑尺寸。

按 `Mod` + `K` 可随时呼出快捷键查看器（Noctalia 的 keybind cheatsheet 面板）。

## 应用启动

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `Space` | Noctalia 应用启动器 |
| `Mod` + `Return` | 终端（Ghostty） |
| `Mod` + `Shift` + `B` | 浏览器（Brave） |
| `Mod` + `Shift` + `F` | 文件管理器（Dolphin） |
| `Mod` + `Shift` + `O` | Obsidian |
| `Mod` + `Shift` + `S` | 思源笔记 |
| `Mod` + `Shift` + `W` | Typora |
| `Mod` + `Shift` + `E` | Godwit 邮件 |
| `Mod` + `Shift` + `N` | 文本编辑器（gnome-text-editor） |
| `Mod` + `Shift` + `T` | Pulse 活动监视器 |
| `Mod` + `Shift` + `M` | MyGo Music |
| `Mod` + `Alt` + `P` | PicGo 上传剪贴板图片 |
| `Mod` + `Alt` + `T` | Transel 划词翻译（Wayland PRIMARY 选区） |
| `Mod` + `Alt` + `Shift` + `T` | Transel 输入翻译 |
| `Mod` + `Alt` + `S` | Transel 设置窗口 |

启用 `myHome.gui.enable` 和 `myHome.gui.apps.utilities.enable` 时，Home Manager 将这三条绑定生成到 `niri-colors/environment.kdl`，并在 Niri 登录时启动 Transel 常驻进程。

Transel 0.3.1 的应用内全局热键只支持 X11，Wayland 下全部失效；上述绑定走的是本地动作接口 `transel --action translate|input|settings`（见 `pkgs/transel/wayland-actions.patch`）。

如果此前已在 Transel 中启用开机自启动，升级后由新版 Transel 正常启动一次即可更新旧的自启动条目。更新后的条目通过 `PATH` 调用 `transel`。

## 工作区

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `1`~`9` | 切换到工作区 1-9 |
| `Mod` + 滚轮上 / 下 | 聚焦显示器上 / 下一个工作区 |
| `Mod` + `Ctrl` + `1`~`9` | 当前窗口移至工作区 1-9 |
| `Mod` + `Shift` + `U` / `I`（或 `Page_Up/Down`） | 工作区整体上 / 下移 |

## 窗口管理

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `Q` | 关闭当前窗口 |
| `Ctrl` + `Alt` + `Delete` | 关闭所有窗口 |
| `Mod` + `F` | 全屏 |
| `Mod` + `Alt` + `F` | 列最大化（全宽） |
| `Mod` + `Ctrl` + `F` | 窗口内全屏 |
| `Mod` + `M` | 窗口最大化到边 |
| `Mod` + `T` | 浮动 / 平铺切换 |
| `Mod` + `Ctrl` + `T` | 切换浮动 / 平铺焦点 |
| `Mod` + `W` | 标签页显示切换 |
| `Mod` + `O` | 窗口总览 |
| `Mod` + `BackSpace` | 恢复窗口不透明度 |
| `Mod` + `-` / `=` | 列宽 -5% / +5% |
| `Mod` + `Shift` + `-` / `=` | 窗口高度 -5% / +5% |
| `Mod` + `[` / `]` | 窗口靠左 / 靠右（并入列） |
| `Mod` + `Shift` + `A` | 添加窗口到列 |
| `Mod` + `.` / `Shift` + `D` | 从列中移除窗口 |
| `Mod` + `Shift` + `←` / `→` | 与左 / 右窗口交换 |
| `Mod` + `Shift` + `↑` / `↓` | 与上 / 下窗口交换（列内） |

## 焦点切换

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `←` / `→` | 左 / 右列焦点 |
| `Mod` + `↑` / `↓` | 上 / 下窗口焦点 |
| `Ctrl` + `Alt` + `Tab` | 循环切换到下一台显示器 |
| `Mod` + `Tab` | 下一个窗口（工作区内） |
| `Mod` + `Shift` + `Tab` | 上一个窗口 |
| `Mod` + `` ` `` | 下一个窗口（按应用过滤） |
| `Mod` + `Shift` + `` ` `` | 上一个窗口（按应用过滤） |

> 这四条属于 niri 的 `recent-windows` 切换器，定义在 `~/.config/niri-colors/overview.kdl`（由 `niri/default.nix` 生成），所以在 `config/binds/` 下 grep 是找不到的。

## 截图

截图走 **Noctalia 自带截图**（不再安装第三方截图工具）。截图先进入内置标注器，
Done 后同时存盘到 `~/Pictures/screenshots` 并复制到剪贴板；标注器内 `Ctrl+C`
只复制、`Ctrl+S` 只存盘、`Esc` 取消。设置声明在 `niri/noctalia.nix` 的
`settings.shell.screenshot`。

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `P` | 区域截图（拖拽选区，然后进入标注器） |
| `Mod` + `Shift` + `P` | 当前窗口截图（然后进入标注器） |

`Mod+Shift+P` 走 `niri-screenshot-window` 而不是 `noctalia msg screenshot-window`：
Noctalia 的窗口截图要求合成器支持 `ext-image-copy-capture-v1`，niri 26.04 未实现
（实测报 "window capture is not available on this compositor"）。该脚本先用 niri
自带的 `screenshot-window` 截到临时文件，再交给 Noctalia 标注器，因此两条截图键的
后续流程（标注、存盘、复制）完全一致。见 `niri/default.nix`。

标注器内无修饰键工具：`m` 移动、`b` 画笔、`h` 高亮、`l` 直线、`a` 箭头、`s` 矩形、
`o` 圆、`t` 文字、`n` 编号、`u` 模糊；`P` 切换是否包含鼠标指针。

> 运行时 `~/.local/state/noctalia/settings.toml` 里的 `[shell.screenshot]` 会覆盖
> Nix 默认值；首次生效需删掉那段再 `noctalia msg config-reload`。

## 系统与会话

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `Alt` + `L` | 锁屏 |
| `Mod` + `Esc` | 会话菜单（关机 / 重启 / 注销） |
| `Mod` + `S` | 控制中心 |
| `Mod` + `Ctrl` + `A` | 控制中心 → 音频面板 |
| `Mod` + `Ctrl` + `B` | 控制中心 → 蓝牙面板 |
| `Mod` + `Ctrl` + `N` | 控制中心 → 网络面板 |
| `Mod` + `Ctrl` + `D` | 控制中心 → 显示面板 |
| `Mod` + `Ctrl` + `P` | 控制中心 → 电源面板 |
| `Mod` + `,` | Noctalia 设置 |
| `Mod` + `Ctrl` + `W` | 壁纸切换 |
| `Mod` + `Ctrl` + `V` | 剪贴板历史（Noctalia 面板） |
| `Mod` + `Shift` + `Space` | 切换顶栏显示 / 隐藏 |
| `Mod` + `K` | 快捷键查看器 |
| `XF86` 音量 / 亮度键 | 音量与亮度控制（Noctalia） |

> 退出 Niri 没有独立快捷键，走 `Mod` + `Esc` 会话菜单注销，或命令行 `niri msg action quit`。

## 窗口规则（自动行为）

- **最大化打开**：VSCode、Logisim、Brave、Zotero、Steam、Windows（RemoteApp 整机会话）
- **浮动打开（居中，统一 1300×850，比例约 3:2）**：Fcitx5 配置、PicGo、qView、LocalSend、QQ、Telegram、Discord、欧陆词典、gnome-text-editor、magpie、Anki、FlClash、disktree、bilibili。尺寸取自 Omarchy `Super + O`（float & pin）的 1300×900，宽度沿用 1300、高度按 3:2 调整为 850 —— 取舍见 `windowrules.kdl` 注释。客户端可自选尺寸，规则保证的是初始尺寸
- **微信主窗口的初始尺寸为 1500×1000**：主窗口同时命中通用浮动规则，由后面的精确匹配规则覆盖初始尺寸。用户反馈 1300×850 太扁，实测 `niri msg action set-window-width/height` 拉到 1500×1000 后客户端正常接受；规则只保证初始尺寸，X11 min_size（845×858）仍可能顶掉高度
- **微信额外禁止全屏**（`open-fullscreen false`）：XWayland 的 satellite 会把「尺寸等于某块输出」的窗口判成全屏，从而盖掉浮动预设 —— 根因与移除条件见 `docs/quirks.md`
- 全局默认平铺，圆角 8px（`geometry-corner-radius`，原为 24，理由见 `docs/themes.md`）
