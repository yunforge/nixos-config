# Ghostty 终端

配置位置：`modules/home-manager/gui/apps/shared/ghostty.nix`（HM 的 `programs.ghostty`）；
着色器在 `modules/home-manager/gui/apps/shared/ghostty-shader/`，由 `xdg.configFile` 部署到
`~/.config/ghostty/shader/`。

## 光标拖尾

`custom-shader = [ "~/.config/ghostty/shader/cursor_trail.glsl" ]` 启用单个 Kitty 样式
光标拖尾：残影取当前光标色，随移动淡出。可调 `DURATION`（默认 0.3s）与
`TRAIL_MAX_OPACITY`（默认 0.35）。
改动后 `ctrl+shift+,`（reload config）或新窗口即可看到。

## 主题

固定暗色，用 ghostty 自带的 **Catppuccin Frappe**：

    theme = "Catppuccin Frappe"

与 Noctalia `dark.terminal` 色槽同值；nvim / bat 使用同族 Catppuccin（随背景在
Frappe / Latte 间切换），eza / fish 跟随终端 ANSI 色，yazi / btop 使用各自内置主题。

**不由 Noctalia 渲染**：仓库已关闭 Noctalia 的应用主题模板（`settings.theme.templates`
为空），终端配色只由 ghostty 自己的 `theme` 决定。

⚠️ 已在运行的窗口不重读主题：主题在窗口创建时写入 surface，运行中的实例即使 reload config
也不换配色。按 `ctrl+shift+,`（reload config）只对新窗口/分屏生效，已开的窗口要关掉重开。

## 窗口装饰与磨砂玻璃

- `window-decoration = auto` + `gtk-titlebar = false`：窗口装饰交给 niri
  （`prefer-no-csd` + 合成器圆角/阴影，见 `docs/themes.md`）。
- **KDE 会话的暗色标题栏**：`ghostty.nix` 用 `symlinkJoin` 包装原包（不重编译，
  D-Bus / systemd 服务改指包装器）；仅在 `XDG_CURRENT_DESKTOP` 含 `KDE` 时前置
  `--window-decoration=client --gtk-titlebar=true --window-theme=dark`，由 GTK 画
  暗色 WhiteSur 标题栏；GTK4 也会加载全局 `square-corners.css`（此前因
  `!important` 被解析器丢弃而失效），仍保留 `--gtk-custom-css` 独立覆盖直角。
  `+action` / `--help` / `--version` 原样透传，
  `-e` / `--` 之后不再注入。其他会话与 macOS 不变。
- 终端**自身**保持不透明（`background-opacity = 1.0`）；半透明与模糊由 niri 的
  window-rule 施加，见 `modules/home-manager/gui/desktop/linux/niri/config/visual/frosted-glass.kdl`：
  `opacity 0.80` + `blur`，匹配 `^(ghostty|com\.mitchellh\.ghostty)$`。
  该规则是**唯一**能让终端毛玻璃生效的地方 —— app-id 写错或该文件解析失败，
  现象都是「窗口变回不透明」，且 niri 会因 include 读不到而拒绝**整份**配置。

## 常用命令

```bash
ghostty +list-themes | grep -i catppuccin   # 确认自带主题名
ghostty +validate-config --config-file ~/.config/ghostty/config
ghostty +show-config                        # 看生效后的完整取值
niri msg action load-config-file            # 改完 niri 配置后强制重载
```
