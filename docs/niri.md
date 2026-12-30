# Niri 快捷键

`Mod` = `Super`（Windows 键）。desktop 通过 `hosts/desktop/default.nix` 的
`desktop.niri.enable = true` 启用 niri；在其它主机显式开启
`mySystem.desktop.niri.enable` 后，SDDM 会提供 niri 会话，Home Manager 会部署配置，
`nix flake check` 也会校验该主机的 niri 配置。

## 配置位置

- `~/.config/niri` 软链到仓库的 `modules/home-manager/gui/desktop/linux/niri/config/`，
  快捷键、窗口规则、输入与视觉参数改完可重载。
- `niri/default.nix` 生成 `~/.config/niri-colors/{layout,overview,environment}.kdl`
  与 `~/.config/niri-outputs/outputs.kdl`：布局结构、概览底色、niri 会话的 Qt 平台
  主题与按需生成的 Transel 绑定，以及显示器配置。
- `Mod+Tab` 系列窗口切换器定义在生成的 `niri-colors/overview.kdl` 的
  `recent-windows.binds` 里，不在 `config/binds/`。
- `config/noctalia.kdl` 是被 `.gitignore` 忽略的可选运行时产物，仓库不提供该文件，
  HM 默认模板为空；运行时启用后由 `config.kdl` 以
  `include "noctalia.kdl" optional=true` 引入，存在时才覆盖焦点环、边框、标签指示器、
  插入提示与最近窗口高亮的默认颜色。`niri-colors/layout.kdl` 负责间距、焦点环宽度、
  标签几何与阴影等结构项及固定工作区底色。
- 光标主题与逻辑尺寸从 `config/visual/cursor.kdl` 读取。

按 `Mod+K` 打开 Noctalia 的快捷键查看器。

## 应用启动

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `Space` | Noctalia 应用启动器 |
| `Mod` + `Return` | 终端（Ghostty） |
| `Mod` + `Shift` + `B` | 浏览器（Brave） |
| `Mod` + `Shift` + `F` | 文件管理器（Bennu） |
| `Mod` + `Shift` + `O` | Obsidian |
| `Mod` + `Shift` + `S` | 思源笔记 |
| `Mod` + `Shift` + `W` | Typora |
| `Mod` + `Shift` + `E` | Godwit 邮件 |
| `Mod` + `Shift` + `N` | 文本编辑器（KWrite） |
| `Mod` + `Shift` + `T` | Pulse 活动监视器 |
| `Mod` + `Shift` + `M` | MyGo Music |
| `Mod` + `Alt` + `P` | PicGo 上传剪贴板图片 |
| `Alt` + `D` | Transel 划词翻译（Wayland PRIMARY 选区） |
| `Alt` + `I` | Transel 输入翻译 |
| `Alt` + `S` | Transel 截图翻译（OCR） |
| `Mod` + `Alt` + `S` | Transel 设置窗口 |

Omarchy 虚拟机由启动器中的 **Omarchy** 条目（`omarchy-vm`）一键打开：
虚拟机未运行时先启动，已运行时直接连接 SPICE；窗口已存在则按 `app-id=omarchy-vm`
聚焦，不会重复开窗。关闭窗口只断开 viewer，虚拟机继续运行，下次点击直接连回；
虚拟机开机口令仍需在客户机窗口内手动输入。

启用 `myHome.gui.enable` 和 `myHome.gui.apps.utilities.enable` 时，Home Manager
会把 Transel 的四条绑定生成到 `niri-colors/environment.kdl`，并在 niri 登录时启动
Transel 常驻进程。Transel 内置全局热键只支持 X11，Wayland 下使用
`transel --action translate|input|ocr|settings` 本地动作接口。翻译弹窗固定标题
`Transel 翻译`，`windowrules.kdl` 以 `app-id=dev.transel` 加标题精确匹配将其浮动并
居中，不固定尺寸，同时关闭焦点环、阴影与背景模糊（弹窗四周有 12px 透明边距，
避免合成器装饰填进边距），设置与历史窗口不受影响。切换系统后需重启 Transel 常驻进程或
重新登录 Niri，才能使用新增 OCR 动作和弹窗标题。首次使用本地截图翻译需在
Transel 设置 → OCR 点击「下载本地 OCR 引擎」和「下载此模型」，普通识别不会自动下载。

## 工作区

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `1`~`9` | 切换到工作区 1-9 |
| `Mod` + 滚轮下 / 上 | 聚焦显示器内下 / 上一个工作区 |
| `Mod` + `Ctrl` + `1`~`9` | 当前列移至工作区 1-9 |
| `Mod` + `Shift` + `U` / `I`（或 `Page_Down/Up`） | 工作区整体下 / 上移 |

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
| `Mod` + `Shift` + `C` | 当前列居中 |
| `Mod` + `W` | 标签页显示切换 |
| `Mod` + `O` | 窗口总览 |
| `Mod` + `BackSpace` | 恢复窗口不透明度 |
| `Mod` + `-` / `=` | 列宽 -5% / +5% |
| `Mod` + `Shift` + `-` / `=` | 窗口高度 -5% / +5% |
| `Mod` + `[` / `]` | 窗口靠左 / 靠右（并入列） |
| `Mod` + `Shift` + `A` | 添加窗口到列 |
| `Mod` + `.` / `Shift` + `D` | 从列中移除窗口 |
| `Mod` + `Shift` + `←` / `→` | 与左 / 右列交换窗口 |
| `Mod` + `Shift` + `↑` / `↓` | 列内上 / 下移动窗口 |

## 焦点切换

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `←` / `→` | 左 / 右列焦点 |
| `Mod` + `↑` / `↓` | 上 / 下窗口焦点 |
| `Ctrl` + `Alt` + `Tab` | 聚焦下一台显示器 |
| `Mod` + `Tab` | 工作区内下一个窗口 |
| `Mod` + `Shift` + `Tab` | 工作区内上一个窗口 |
| `Mod` + `` ` `` | 下一个窗口（按 app-id 过滤） |
| `Mod` + `Shift` + `` ` `` | 上一个窗口（按 app-id 过滤） |

后四条属于 `recent-windows` 切换器，定义在生成的
`~/.config/niri-colors/overview.kdl`，在 `config/binds/` 下搜不到。

## 截图

截图使用 Noctalia 标注器：区域截图由 Noctalia 直接完成，窗口截图由 niri 截取后交给
同一标注器；Done 后存盘到 `~/Pictures/screenshots` 并复制到剪贴板。标注器内 `Ctrl+C`
只复制、`Ctrl+S` 只存盘、`Esc` 取消。设置声明在 `niri/noctalia.nix` 的
`settings.shell.screenshot`。

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `P` | 区域截图，进入标注器 |
| `Mod` + `Shift` + `P` | 当前窗口截图，进入标注器 |

`Mod+Shift+P` 走 `niri-screenshot-window`：先由 niri 截取当前窗口到临时文件，
再交给 Noctalia 标注器，后续流程与区域截图一致。见 `niri/default.nix`。

标注器内无修饰键工具：`m` 移动、`b` 画笔、`h` 高亮、`l` 直线、`a` 箭头、`s` 矩形、
`o` 圆、`t` 文字、`n` 编号、`u` 模糊；`P` 切换是否包含鼠标指针。

运行时 `~/.local/state/noctalia/settings.toml` 的 `[shell.screenshot]` 会覆盖 Nix
默认值；首次生效需删掉该段再 `noctalia msg config-reload`。

## 系统与会话

| 快捷键 | 功能 |
|--------|------|
| `Mod` + `Alt` + `L` | 锁屏 |
| `Mod` + `Esc` | 会话菜单（关机 / 重启 / 注销） |
| `Mod` + `S` | 控制中心 |
| `Mod` + `Ctrl` + `A` | 控制中心 → 音频 |
| `Mod` + `Ctrl` + `B` | 控制中心 → 蓝牙 |
| `Mod` + `Ctrl` + `N` | 控制中心 → 网络 |
| `Mod` + `Ctrl` + `D` | 控制中心 → 显示 |
| `Mod` + `Ctrl` + `P` | 控制中心 → 电源 |
| `Mod` + `,` | Noctalia 设置 |
| `Mod` + `Ctrl` + `W` | 壁纸切换 |
| `Mod` + `Ctrl` + `V` | 剪贴板历史 |
| `Mod` + `Shift` + `Space` | 切换顶栏显示 / 隐藏 |
| `Mod` + `K` | 快捷键查看器 |
| `XF86` 音量 / 亮度键 | 音量与亮度控制（Noctalia） |

退出 niri 没有独立快捷键，走 `Mod+Esc` 会话菜单注销，或执行
`niri msg action quit`。

## 窗口规则

- **最大化打开**：VSCode、Logisim、Brave、Zotero、Steam、Windows（RemoteApp 整机会话）、Omarchy（SPICE 整机）
- **浮动打开，初始 1300×850**：Fcitx5 配置、PicGo、qView、LocalSend、QQ、Telegram、
  Discord、欧陆词典、KWrite、magpie、Anki、FlClash、disktree、giligili。
  客户端仍可自选尺寸，规则只保证初始尺寸。
- **微信**：主窗口浮动，初始 1500×1000（专用规则，不走 1300×850 组）；
  X11 min_size（845×858）仍可能顶掉高度
- **微信禁止全屏**（`open-fullscreen false`）：避免 xwayland-satellite 把尺寸等于输出的
  窗口判成全屏，从而盖掉浮动规则
- 全局默认平铺，窗口圆角 8px
