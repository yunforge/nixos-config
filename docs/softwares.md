# 软件方案

GUI 应用主要由 Home Manager 管理；Steam、SDDM 等桌面组件由 NixOS 系统模块提供。
本文只列 **Linux 工作站**（desktop / laptop）的 GUI 应用
（`modules/home-manager/gui/apps/linux/` + `gui/apps/shared/`）；各设备的用户环境组合
（工作站 / 服务器 / WSL / MacBook 各装什么）见 `docs/architecture.md` 的「角色组合」，
CLI / TUI / 工具链见 `docs/environment.md`。

## 桌面环境

| 组件 | 软件 |
|------|------|
| 窗口管理器（desktop） | [Niri](https://github.com/YaLTeR/niri) - Wayland 平铺合成器 |
| 桌面环境（desktop / laptop） | KDE Plasma 6（Wayland）；desktop 默认登录 Plasma，也可在 SDDM 选 Niri，laptop 仅 Plasma |
| Shell（desktop 的 Niri 会话） | [Noctalia](https://github.com/noctalia-dev/noctalia-shell) - 启动器 / 控制中心 / 壁纸 / 锁屏 |
| 显示管理器 | SDDM（Wayland greeter；Plasma 主机用 kwin 合成器，其余用 weston kiosk） |
| 输入法 | 水杉输入法（`msime-fcitx5`，基于 Fcitx5；见 `docs/input.md`） |

> **KDE 自带应用已裁剪**：`modules/nixos/desktop/plasma.nix` 用 `environment.plasma6.excludePackages`
> 剔除了与下方应用功能重复的 KDE 自带程序（konsole、dolphin、dolphin-plugins、baloo-widgets、
> gwenview、okular、elisa、ark、ffmpegthumbs、khelpcenter、krdp、qrca、discover、
> plasma-workspace-wallpapers、union），
> 只保留 KWin / plasmashell / systemsettings 等桌面本体，以及 fcitx5 依赖的虚拟键盘组件。
> 文件管理器改用 Bennu（`Mod+Shift+F`），终端改用 Ghostty
> （`modules/home-manager/gui/apps/shared/ghostty.nix`，Linux 走 HM 装包）。
> 要恢复某个 KDE 应用，从该列表里删掉即可。

## 终端

| 组件 | 软件 |
|------|------|
| 终端模拟器 | Ghostty（Catppuccin Frappe，见 `docs/ghostty.md`）、tty7（`pkgs/tty7` 自维护包） |
| Shell | Fish（含大量自定义别名） |
| 终端复用器 | tmux（Omarchy 按键布局，见 `docs/tmux.md`） |
| 终端文件管理器 | Yazi（`y`） |

## 浏览器与通讯

| 类别 | 软件 |
|------|------|
| 浏览器 | Brave（desktop 的 `Mod`+`Shift`+`B`，`pkgs/brave` 自维护包）、Zen Browser（仍安装，未绑定快捷键） |
| 通讯 | Discord、Telegram、微信（XWayland 适配）、QQ、腾讯会议（wemeet）、Godwit（AI 邮件客户端，`pkgs/godwit`） |

## 开发工具

| 类别 | 软件 |
|------|------|
| 编辑器 | Neovim、VSCode（**只装本体**，扩展由 VSCode 自带的 Settings Sync 管理）、RSCode（Rust 重写的 VS Code，`pkgs/rscode`）、Winc（原生 Rust 编辑器，`pkgs/winc`） |
| IDE | JetBrains CLion（打包时补 skiko 渲染库）、Qt Creator |
| AI 编程 | Claude Code、pi-coding-agent、Codex、herdr |
| Git | git、lazygit、GeeTree（大型仓库 Git 客户端，`pkgs/geetree`） |
| 容器 | Distrobox + Podman、lazydocker |
| 嵌入式 | PlatformIO（STM32 / ESP32 / AVR / RP2040 工程框架）、交叉链（arm-none-eabi / armv7l-gnueabihf / aarch64-linux-gnu / riscv64-none-elf / avr-gcc + avr-libc）、SDCC（8051/STM8/Z80）、pyocd、probe-rs、esptool / espflash、avrdude、picotool、stlink、picocom |
| 数据库 | HeidiSQL |

## 生产力与笔记

| 软件 | 用途 |
|------|------|
| Obsidian / 思源笔记 | 笔记 |
| Typora | Markdown 写作（`pkgs/typora` 自维护包） |
| Zotero | 文献管理（nixpkgs 包，数据目录沿用 `~/Apps/Zotero`） |
| Folo | RSS 阅读器（`pkgs/folo`） |
| Dalibre | calibre 书库管理器（原生 Go 程序，直接读写 calibre 库；`pkgs/dalibre`。书内网页预览依赖已移除的 WebKitGTK 4.0，不可用） |
| Anki | 记忆卡片 |
| XMind | 思维导图 |

## 媒体与工具

| 软件 | 用途 |
|------|------|
| mpv | 视频播放器，uosc「Cupertino」定制界面（配置 vendored 在 `modules/home-manager/gui/apps/linux/mpv/`，说明见该目录 README）；默认打开方式由桌面「默认应用」设置管理 |
| umpv | mpv 自带的单实例包装：新文件追加到已在播放的实例，不另开窗口；桌面条目 `umpv.desktop` 不进应用菜单 |
| OBS Studio | 录屏 / 直播 |
| Noctalia 自带截图 | desktop 的截图入口（标注器）：`Mod+P` 区域截图由 Noctalia 完成，`Mod+Shift+P` 由 Niri 截窗后交 Noctalia 标注；结果进剪贴板并存到 `~/Pictures/screenshots`，见 `docs/niri.md` |
| PicGo | 剪贴板图片上传图床 |
| Pulse / btop / fastfetch | 系统监控（Pulse 为原生 Go 程序，含进程 / CPU / 内存 / GPU / 磁盘 / 网络 / 电池与托盘；`pkgs/pulse`） |
| ddcutil（配合 Noctalia） | 显示器亮度控制 |
| qView / Papers / Foliate | 看图 / PDF / 电子书 |
| LocalSend | 局域网文件传输 |
| 欧陆词典 | 查词 |
| Mister Download Manager | 下载管理器（Rust 原生，支持浏览器集成 / BT / 视频站点；自维护包见 `pkgs/misterdownloadmanager`） |
| Logisim Evolution | 数字电路模拟 |
| FlClash | 代理客户端（`media.nix`；仅系统代理模式） |
| GiliGili | B 站桌面客户端（第三方，GPUI，自维护包见 `pkgs/giligili`；取代原 `bilibili`） |
| disktree | 磁盘占用树状图（`pkgs/disktree`） |
| Transel | 划词翻译、截图 OCR 与多接口对照（`pkgs/transel`） |
| 迅雷 UOS | 下载管理器（nixpkgs `xunlei-uos`，FHS 包装） |
| gnome-text-editor | 轻量文本编辑器（`note` 别名打开便签） |
| file-roller | 压缩包管理 |
| Magpie | 各 AI agent 的模型选择器（带托盘的桌面版，链接 WebKitGTK；自维护包见 `pkgs/magpie`） |

## 游戏

| 软件 | 用途 |
|------|------|
| Steam | 游戏平台（desktop 主机） |
| MangoHud | 性能监控（游戏启动项：`mangohud %command%`） |
| GameMode | 提频（`gamemoderun %command%`） |
| Gamescope | 独立合成器（`gamescope -- <app>`） |
| Moonlight | `desktop` 主机的远程串流客户端，使用视频区域键盘捕获补丁 |
| steamguard-cli | Steam 2FA 验证码 |

## 系统工具（CLI）

eza、zoxide、bat、fzf、ripgrep、fd、jq、yq、tldr、duf、btop、htop、glow、hugo、ffmpeg、
yt-dlp、net-tools、tree、unzip、dust、file、gzip、ncdu、delta、lazydocker、fastfetch；
Linux 另装 sysstat、iotop、powertop、perf。

其中 `tldr` 由 `programs.tealdeer` 提供，装的是 Rust 实现的 tealdeer（命令名仍叫 `tldr`）：
页缓存落在 `~/.cache/tealdeer`，配置在
`~/.config/tealdeer/config.toml`，并由 `services.tldr-update`（weekly systemd user timer；
darwin 上是 launchd agent）定期 `tldr --update`。缓存缺失时首次调用会自己拉一份
（`settings.updates.auto_update = true`）。dust / yq / sysstat / git-repo 上游没有
`programs.<name>` 模块，仍在 `home.packages`。

## 字体

| 字体 | 用途 |
|------|------|
| Maple Mono NF（CN） | 等宽 / 代码 |
| PingFang SC（苹方） | 界面主字体（`pkgs/pingfang-sc`，自维护 unfree 包，6 个字重；家族名常量 `myLib.theme.fontSans`） |
| Noto Sans CJK SC | PingFang 之外的全量 CJK 兜底（谚文、罕用汉字）；等宽场景走 Noto Sans Mono CJK SC（`fonts.packages` 显式安装，不依赖默认包集） |
| CupertinoIcons | mpv 的 uosc 界面图标（随 `gui/apps/linux/mpv` 安装；名字在 uosc Lua 里写死，字形为 Cupertino Icons 私有区码位，故必须自带） |
| LXGW WenKai（霞鹜文楷） | 等宽上下文的 CJK 回退（ghostty 配 Mono 变体；localConf 逐名兜底）与显式文楷请求 |
| Noto Serif CJK SC | 衬线链主字体（对位 macOS Songti SC） |
| Noto Color Emoji | Emoji |
