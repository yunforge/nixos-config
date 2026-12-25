# Sunshine / Moonlight 串流

desktop 用一块不接线的 DP-1 作为虚拟平板输出，EDID 的目标模式是
2800x1752@120。Sunshine 通过 Wayland（wlr-screencopy）捕获这块屏；实际送到
客户端的帧率与编码格式由 Moonlight 协商和主机负载决定。实现见
`hosts/desktop/sunshine.nix`，EDID 生成器见 `hosts/desktop/sunshine-edid.py`，
平台坑位见 `docs/quirks.md`。

## 部署

首次部署或改动 EDID / `video=` 参数后：

```bash
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop
sudo reboot
```

DP-1 的 EDID 由内核参数 `drm.edid_firmware=DP-1:edid/sunshine-tablet.bin` 指定，
同一份 EDID 文件也通过 `boot.initrd.extraFirmwarePaths` 放进 initrd，两者都需要重启
生效。开机不再用 `video=DP-1:e` 常开连接器：DP-1 平时保持断开、对桌面不可见，
只在 Sunshine 服务启动时由服务写 `/sys/class/drm/card*-DP-1/status` 强制连接，
停止时写 `off` 断开；该 status 由 udev 规则交给主用户写入，不需要 sudo。

只改 Sunshine 的捕获 / 编码配置不需要重启：`nixos-rebuild switch` 后重启已运行的
用户服务：

```bash
systemctl --user restart sunshine
```

`capture=wlr`、`encoder=nvenc` 是固定配置；实际编码格式与帧率由客户端协商和主机
负载决定。

## 手动启动

Sunshine 用户服务不随 `graphical-session.target` 自动启动：Plasma 会话没有
`NIRI_SOCKET`，自动启动只会每 5 秒失败重试。需要串流时在 Niri 会话里手动启动：

```bash
systemctl --user start sunshine
systemctl --user stop sunshine
```

启动前会先确认 Niri 会话与 IPC 可用，再强制连接 DP-1 并等待它按目标模式出现在
Niri 中；停止或启动失败时会把 DP-1 断开。未在 Niri 会话中启动会立即失败，且不会
留下虚拟屏。

## 会话与输出

- DP-1 的 EDID 首选模式是 2800x1752@120；niri 的 `outputs.kdl` 也显式钉住该模式，
  并把逻辑缩放设为 2.0（逻辑面积约 1400x876）。wlr 捕获完整物理像素，缩放只影响
  窗口布局，不影响串流分辨率。
- Sunshine 固定 `capture=wlr`、`encoder=nvenc`、`output_name=DP-1`。wlr 捕获不需要
  `CAP_SYS_ADMIN`；NVENC 需要 `libcuda.so.1`，用户服务注入
  `LD_LIBRARY_PATH=/run/opengl-driver/lib`。
- 服务启动时先写 `status=on` 强制连接 DP-1（DRM 按 `drm.edid_firmware` 回退加载
  合成 EDID 并发出 hotplug），随后启动守卫读取 `NIRI_SOCKET` 指向的 Niri IPC
  （`niri msg -j outputs`）并轮询等待：DP-1 必须已启用且当前模式为
  2800x1752@120000（允许 ±1Hz），否则服务失败并断开 DP-1。Desktop 应用在每次
  开流前再检查一次；IPC 不可用时直接失败，不回退 sysfs。

## 系统托盘

`system_tray = "disabled"`，规避上游 #2778 的托盘死锁。

## 首次设置

1. 在 Niri 下执行 `systemctl --user start sunshine`，再运行 `niri msg outputs`，
   确认 DP-1 为 2800x1752@120Hz。
2. 本机打开 <https://localhost:47990>。Web UI 只允许本机
   （`origin_web_ui_allowed = "pc"`），防火墙未放行 47990。
3. 设置 Web UI 用户名 / 密码。配对时 Moonlight 显示 PIN，在 Sunshine Web UI 的
   PIN 输入框填入完成配对。
4. 在 Moonlight 里选择 Desktop 或 Steam 开始串流。
5. 应用列表由 `services.sunshine.applications` 声明（当前为 Desktop、Steam），
   不要在 Web UI 里增删；配对和客户端参数仍可在 Web UI 调整。

## 应用

| 应用 | 行为 |
|------|------|
| Desktop | 只开流，不启动程序 |
| Steam | 启动 Steam 大屏模式，游戏从这里启动 |

两个应用开流前都会校验 DP-1。Desktop 只校验，不改变 Niri 焦点，捕获 DP-1 当前
内容。Steam 还会把 Niri 焦点移到 DP-1：niri 的新窗口开在当前聚焦的输出上，不移动
的话 Steam 和游戏会落在物理屏。串流结束时 Steam 条目把焦点还给开流前的输出
（记录在 `$XDG_RUNTIME_DIR/sunshine-steam-prev-output`）。

Steam 开流时 PC 侧键鼠焦点会移到 DP-1，串流结束再还回去。要把已开在物理屏的窗口
移到平板端：

```bash
niri msg action move-window-to-monitor --id <窗口 id> DP-1
```

窗口 id 见 `niri msg windows`。

已知限制：Steam 已在运行且窗口在物理屏时，Steam 条目不会搬动已有窗口，只保证之后
新开的窗口落在 DP-1；此时在平板端用 Desktop 条目串流会看不到 Steam。

## 端口

只放行 Moonlight 的固定端口（Sunshine base port 47989）：

| 协议 | 端口 |
|------|------|
| TCP | 47984, 47989, 48010 |
| UDP | 47998, 47999, 48000, 48002, 48010 |

UPnP 关闭；TCP 47990（Web UI）只允许本机访问，不对外放行。

## Moonlight 客户端

- 配对后按 DP-1 的目标模式把客户端设为 2800x1752、120 FPS；实际帧率受主机负载、
  编码器和网络影响。
- 码率按局域网带宽调整。
- 串流启动失败时先看 `systemctl --user status sunshine` 和
  `journalctl --user -u sunshine`，确认 DP-1 已启用且模式正确。
