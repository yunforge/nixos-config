# Fcitx5 中文输入法

配置只在系统层 `modules/nixos/desktop/default.nix`；Home Manager 不托管 fcitx5
的配置文件。

## 组成

- 输入法框架：`fcitx5`，`waylandFrontend = true`
- 插件：`kdePackages.fcitx5-configtool`、`kdePackages.fcitx5-qt`（Qt5/6）、
  `fcitx5-gtk`（GTK3/4）、`msime-fcitx5`（水杉输入法）
- 水杉插件来自 flake 输入 `msime`，由 `modules/nixos/core/default.nix` 的 overlay
  接入。插件加载进 fcitx5 进程，必须和系统上的 fcitx5 使用同一份 nixpkgs。
- 包内同时提供 `msime-linux-setup`，已放进 `environment.systemPackages`。

## 首次配置

安装包不带词库。运行一次：

```bash
msime-linux-setup --download
```

它按包内词库锁下载并校验词库（首次约 320 MB）、准备状态目录，并尝试把「水杉
输入法」加入正在运行的 Fcitx5 或 IBus，启用在线候选、语音输入与剪贴板历史的用户
服务。仓库未接入上游 `programs.msime` 模块，这些服务单元不由 NixOS 声明；启用失败
时按输出提示处理。输入法未自动加入列表时，用 `fcitx5-configtool` 添加「水杉输入法」。

## 升级后重启

niri 等非 KDE 会话由 systemd 用户单元拉起 fcitx5：

```bash
systemctl --user restart app-org.fcitx.Fcitx5@autostart.service
```

重新登录也可以。不要用 `fcitx5 -r`：它拉起的进程会脱离 systemd 单元，后续 restart
与 journal 都管不到。

## 环境变量

原生 Wayland 应用（GTK3/4、Qt6）不设 `GTK_IM_MODULE` / `QT_IM_MODULE`：候选窗走
text-input-v3 → niri（input-method-v2 中转）→ fcitx5 classicui。全局只保留：

```nix
XMODIFIERS = "@im=fcitx";   # XIM 兜底
SDL_IM_MODULE = "fcitx";
GLFW_IM_MODULE = "fcitx";
NIXOS_OZONE_WL = "1";
```

`environment.sessionVariables` 会写入 `/etc/pam/environment`，其中 `XMODIFIERS`
的 `@` 需按 pam_env 规则写成 `\@im=fcitx` 才不触发展开告警；`environment.variables`
用 `mkForce` 保持上面的真值（见 `docs/quirks.md`）。

XWayland 下的 Qt 应用（微信、欧陆词典等）由 `lib/default.nix` 的
`wrapQtXWayland` 按应用注入 `GTK_IM_MODULE` / `QT_IM_MODULE` / `XMODIFIERS`。
Qt5 没有 XIM 支持，`XMODIFIERS` 兜不住，必须按应用 wrap。其它 X11 GTK 应用若
XIM 体验不可接受，也照同样方式按应用注入 `GTK_IM_MODULE=fcitx`。

## 候选窗外观

仓库不托管 fcitx5 主题，`~/.config/fcitx5/conf/classicui.conf` 由用户自行管理。
主题、字体、DPI、候选方向用 `kdePackages.fcitx5-configtool` 修改，改动会保留。

仓库 overlay 的 `pkgs/fcitx5/nine-slice-align.patch` 把 classicui 的 `sizeHint()`
宽高向上对齐 4 逻辑像素，使 resize/repaint 的逻辑→设备取整往返可逆，避免分数缩放
下候选窗出现 1px 缝。

## XWayland 候选窗缩放

fcitx5 按输入上下文所属显示选择后端：原生 Wayland 客户端走 WaylandUI，跟随
合成器分数缩放；XWayland 客户端走 XCBUI，缩放为 `Xft.dpi / 96`。

xwayland-satellite ≥ 0.8.3 会在启动及缩放变化时把 `Xft.dpi = 96 × scale` 写入
X11 的 `RESOURCE_MANAGER`（上游 PR #477），fcitx5 监听后立即重读，无需重启输入法。
混合缩放时 satellite 取所有输出中的最小 scale，`Xft.dpi` 随该 scale 变化。

验证：

```bash
xrdb -query | grep Xft.dpi
fcitx5-diagnose | grep -A2 'Group \[x11::0\]'
```

## 输入法切换键

`~/.config/fcitx5/config` 不由 Home Manager 托管，键位由用户自行配置。
要改键位，用 `kdePackages.fcitx5-configtool`，改动会保留。

## KDE Plasma 会话

niri 与 KDE 对 fcitx5 的启动方式不同，`modules/nixos/desktop/plasma.nix` 为 KDE
会话做了两处覆盖：

- `/etc/xdg/kwinrc` 的 `[Wayland] InputMethod` 默认选中 Fcitx 5。KWin 只承认由它
  自己用专用 `WAYLAND_SOCKET` 拉起的实例，只有这条连接能承担 input-method-v2 角色。
  用户在「系统设置 → 虚拟键盘」里的选择优先。
- `/etc/xdg/autostart/org.fcitx.Fcitx5.desktop` 在 `XDG_CURRENT_DESKTOP=KDE` 或
  `XDG_SESSION_DESKTOP=plasma` 时直接退出，避免普通 systemd 实例先抢占；其它会话仍
  `exec fcitx5`。

KDE 下 fcitx5 是 KWin 的子进程，不在 `app-…@autostart.service` 名下。看日志用：

```bash
journalctl --user -b | grep fcitx
```

重启用「系统设置 → 虚拟键盘 → 重新选择 Fcitx 5」或重新登录；
`systemctl --user restart app-…@autostart.service` 在 KDE 下不会重启它。

## 管理

```bash
# 诊断
fcitx5-diagnose

# niri 等非 KDE 会话的日志
journalctl --user | grep org.fcitx
```

- fcitx5 配置：`~/.config/fcitx5`
- 水杉用户数据与词库：`~/.local/share/msime`
- niri 的 `startup.kdl` 不 spawn fcitx5，避免与 systemd 单元抢 DBus 名
- `fcitx5-diagnose` 的插件列表可能不完整，不代表插件没有加载
