# Sunshine / Moonlight 串流

desktop 用一块不接线的 DP-1 作为虚拟平板输出，Sunshine 通过 Wayland
（wlr-screencopy）捕获这块屏，Moonlight 收到 2800x1752@120Hz。实现与平台坑位见
`hosts/desktop/sunshine.nix`、`docs/quirks.md`；本文只写部署与使用。

## 部署

首次部署或改动 EDID/`video=` 参数：

```bash
sudo nixos-rebuild switch --flake path:$HOME/Projects/nixos-config#desktop
sudo reboot
```

必须带 `path:` 前缀：EDID 等生成源文件是未跟踪文件，普通 `--flake` 会按 git 树求值而漏掉它们。
EDID 在 initrd 中加载，不是内核启动参数；`video=DP-1:e` 强制连接器，需要重启才生效。

只改 Sunshine 的捕获/编码配置不需要重启：`nixos-rebuild switch` 后重启用户服务即可。
当前已安装的虚拟屏实测以 2800x1752@120 启用，wlr + NVENC 探针已找到 H.264 与 HEVC。

## 会话与输出

- DP-1 的 EDID 首选模式是 2800x1752@120；niri 的 `outputs.kdl` 再显式钉住模式，
  并把逻辑缩放设为 1.2（与 DP-3 相同，避免 xwayland-satellite 把全局最小缩放
  压到 1.0）。wlr 捕获的是输出缓冲的完整物理像素，1.2 只影响窗口布局，不影响
  串流分辨率。
- Sunshine 固定 `capture=wlr`、`encoder=nvenc`、`output_name=DP-1`。wlr 捕获走
  Niri 的 Wayland 会话，不需要 CAP_SYS_ADMIN；NVENC 需要 `libcuda.so.1`，由
  用户服务注入 `LD_LIBRARY_PATH=/run/opengl-driver/lib`。
- 输出不存在时启动守卫会让服务失败；Desktop 应用的 prep-cmd 在每次开流前再
  检查一次。守卫只认可用的 active Niri IPC（`NIRI_SOCKET` + `niri msg -j
  outputs`）：DP-1 必须已启用且当前模式为 2800x1752@120000，否则拒绝启动。
  不再回退到 sysfs——wlr 捕获本来就依赖合成器，没有 Niri 会话无法工作。

## 系统托盘

Sunshine 的 `system_tray` 固定为 `"disabled"`：RTSP 握手阶段（`update_tray_playing`，
早于 ANNOUNCE 200）会在 Qt `QLatch` 里等待托盘更新，托盘线程卡住即整体挂死。
上游 issue #2778；客户端连接后日志先报 ping 超时、随后无响应时优先怀疑这一点。

## 首次设置

1. 登录 Niri 会话，执行 `niri msg outputs`，确认 DP-1 为 2800x1752@120Hz。
2. 本机打开 <https://localhost:47990>。Web UI 只允许本机（`origin_web_ui_allowed = "pc"`），
   防火墙也没有放行 TCP 47990。
3. 设置 Web UI 用户名/密码。配对时 Moonlight 显示 PIN，在本机 Sunshine Web UI 的
   PIN 输入框填入该 PIN 完成配对。
4. 在 Moonlight 里选择 Desktop 或 Steam 应用开始串流。
5. 应用列表由 `services.sunshine.applications` 声明（当前有 Desktop、Steam），不要在
   Web UI 里增删；配对和客户端参数仍可在 Web UI 调整。

## 应用

| 应用 | 行为 |
|------|------|
| Desktop | 只开流，不启动任何程序 |
| Steam | 以大屏模式启动 Steam，游戏从这里启动 |

两个应用开流前都会校验 DP-1。Steam 还会把 niri 焦点挪到 DP-1：niri 的新窗口开在
当前聚焦的输出上，不挪的话 Steam 和游戏会落在物理屏上，平板端只看得到空桌面。
串流结束时焦点还给开流前的那块屏（记录在 `$XDG_RUNTIME_DIR/sunshine-steam-prev-output`）。

串流中 PC 侧的键鼠焦点在 DP-1 上。要把某个已经开在物理屏的窗口挪到平板端，用
`niri msg action move-window-to-monitor --id <窗口 id> DP-1`（窗口 id 见 `niri msg windows`）。

已知限制：Steam 已在运行且窗口在物理屏时，Steam 条目不会搬动已有窗口，只保证之后
新开的窗口落在 DP-1；这时在平板端用 Desktop 条目串流会看不到 Steam。

## 端口

只放行 Moonlight 的固定端口（Sunshine base port 47989）：

| 协议 | 端口 |
|------|------|
| TCP | 47984, 47989, 48010 |
| UDP | 47998, 47999, 48000, 48002, 48010 |

UPnP 关闭；TCP 47990（Web UI）不对外。

## Moonlight 客户端

- 配对后手动把分辨率设为 2800x1752、帧率设为 120 FPS（EDID/模式只提供 120Hz）。
- 码率按局域网带宽调整；串流启动失败时先看 `systemctl --user status sunshine`
  和 `journalctl --user -u sunshine`，确认 DP-1 已启用且模式正确。
