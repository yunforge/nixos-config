# 平台适配特殊处理（坑位清单）

只保留当前仍需使用的规避措施与约束。每条写「现状 / 根因 / 移除条件」，上游修复或配置撤销后删除对应条目；细节放源码注释与对应 `docs/` 文档。

## 系统与包管理

- **国内 Nix 镜像使用 USTC**：`modules/shared/nix.nix` 的 `substituters` 指向
  `mirrors.ustc.edu.cn/nix-channels/store`，`modules/nixos/networking/proxy.nix` 的
  `no_proxy` 同步放行该域名。**移除条件**：更换镜像时两处同步修改。
- **D-Bus 重复服务注册日志**：`makeDBusConf` 把默认含 `system.path` 的 `services.dbus.packages` 与各模块重复追加的包逐个写成 `<servicedir>`，会话总线又经 `<standard_session_servicedirs/>` 扫描同一 `system-path` 与 HM profile，启动时报上百条 `Ignoring duplicate name`（同一文件多目录发现，非名字冲突）。`modules/nixos/core/default.nix` 的 overlay 在生成后按 system-path 覆盖关系裁剪/去重 `<servicedir>` 且原样保留 `<includedir>` 策略（会话侧依赖 PAM 注入的 `XDG_DATA_DIRS` 含 `/run/current-system/sw/share`）。**移除条件**：nixpkgs 的 `makeDBusConf` 自行去重/裁剪。
- **自动升级固定走本机 flake**：定时任务先固定本机仓库当前 HEAD 提交，按 `git+file` 指向该 rev，目标主机名必须与 `nixosConfigurations` 属性同名。工作树有未提交改动或未跟踪且未忽略的文件时记日志跳过本次，Git 命令失败则服务失败，检查后工作树再变化不影响本次构建。`flags = [ "--no-update-lock-file" ]`、`upgrade = false`、`allowReboot = false`，锁仍由维护者手动更新并提交，手动升级行为不变。
- **nixpkgs 已移除 brave**：`pkgs/brave` 从官方 apt deb 自维护；Chromium 的字体 broker 只允许 `/usr/share/fonts`，包内把字体 buildEnv 整体 ro-bind 到该路径并配专用 fontconfig，不能拆。**移除条件**：nixpkgs 重新收录有维护者的 brave，且该 Chromium 版本不再限制字体目录。
- **nixpkgs 已移除 flclash**：`pkgs/flclash` 从上游 deb 自维护，GUI 与 core 必须同目录；store 不允许 setuid，故 TUN 模式不可用，代理走系统代理模式（客户机透明转发用 redsocks + mihomo，不依赖 TUN）。**移除条件**：nixpkgs 重新收录可用版本。
- **gtk+ 被标 broken 但 xunlei-uos 仍依赖**：`modules/nixos/core/default.nix` 只对 `"gtk+"` 设置 `problems.handlers."gtk+".broken = "ignore"`，不使用全局 `allowBroken`。**移除条件**：xunlei-uos 迁到 GTK3/4，或 gtk2 被移除后改用自维护包。
- **CLion 被标 insecure**：上游内置 .NET/JDK 与 brotli 的 CVE 已由 nixpkgs 打包修掉，`development.nix` 只从 `meta.knownVulnerabilities` 剔除 `CVE-2026-111497`、`CVE-2026-114938`。**移除条件**：nixpkgs 收录 2026.3.0.2+ 并撤销标记。
- **msime 的 crane 依赖必须补 outputHashes**：上游 nix 打包未给 `llama-cpp-rs` / `tauri-nspanel`，crane 会退回求值期联网的 `builtins.fetchGit { submodules = true; }` 并抓取全部 ref。`modules/nixos/core/default.nix` 的 `msimeCrane` 注入 `outputHashes` 后改走 `pkgs.fetchgit`；升级 msime 后 Cargo.lock 的 rev 变化必须重算：`nix-prefetch-git --url <repo> --rev <rev> --fetch-submodules`。**移除条件**：上游在 Linux nix 打包中补上 `outputHashes`。
- **agent-browser / Playwright 下载的 Chrome 缺 RPATH**：`install --with-deps` 只会调用 apt/dnf/yum，NixOS 上不可用；`programs.nix-ld.libraries` 已补齐 Chrome 的直接依赖，由 nix-ld 注入 `NIX_LD_LIBRARY_PATH`。**移除条件**：上游支持 NixOS 或 Chrome 自带 RPATH。
- **hf-mirror 不代理 Xet 存储**：xet 文件仍 302 到官方 `cas-bridge.xethub.hf.co`，无代理主机不可达；`python.nix` 设 `HF_HUB_DISABLE_XET=1` 回退普通 HTTP。**移除条件**：hf-mirror 完整代理 Xet。
- **SEGGER J-Link 下载被 AWS WAF 拦截**：nixpkgs 的 fetchurl 收到 `202 x-amzn-waf-action: challenge`。用浏览器下载 `JLink_Linux_V970_x86_64.tgz`，核对 SRI 后执行 `nix-store --add-fixed sha256 <file>` 入 store；`embedded.nix` 使用完整版（headless 变体不含 `JLinkExe`）。**移除条件**：WAF 取消，或 nixpkgs 改用可脚本下载的镜像。
- **改用户名会重建账户，不是改名**：NixOS 按用户名索引 uid-map 与 subuid；`mySystem.users.<主用户>` 已用 `mkDefault` 钉死 `uid = 1000`、`subIdStart = 100000`。改名仍需手动迁移 `/home/<旧名>` 并刷新 HM 软链；msime 的 `runtime-options.json` 等文件保存绝对 home 路径，用 `grep -rl /home/<旧名> ~/.config/msime-client` 定位替换后再执行 `msime-linux-setup --register`。
- **WSL2 代理地址探测**：NAT 与 mirrored 两种网络模式的宿主地址不同，`hosts/wsl/proxy.nix` 的 `clash-proxy-env` 用 `pkgs.runtimeShell` 探测回环、默认网关、`resolv.conf` 的 nameserver，成功才写 `/run/clash-proxy/env`，同名 timer 每分钟重探；`nix-daemon`、`nixos-upgrade` 与 fish 读取该文件。**移除条件**：不再需要兼容两种网络模式。
- **无 GUI 主机上 tmux 持久化不随登录启动**：WSL 与 server 没有 `graphical-session.target`，`profiles/wsl.nix` 与 `profiles/server.nix` 将 `loginTarget` 改为 `default.target`；`hosts/wsl/default.nix` 为用户开启 `linger`，server 则由系统 `profiles/server.nix` 在 HM 侧 tmux 持久化启用且目标为 `default.target` 时开启，避免最后一个 SSH 会话退出触发 ExecStop 收掉 tmux server；`wsl --shutdown` 不走正常停机，关机前用 `tmux-persist-save`。**移除条件**：无 GUI 主机提供图形 target，或模块能自动探测登录目标。
- **Docker Hub 国内镜像**：`modules/nixos/desktop/distrobox.nix` 将 `docker.io` 指向华为 SWR 的 `ddn-k8s` 路径，Podman 自动重写路径并在失败时回退官方源。**移除条件**：该镜像下线或出现更稳定的公共镜像。
- **macOS Homebrew 激活会卸载未声明包**：`modules/darwin/gui.nix` 使用 `homebrew.onActivation.cleanup = "uninstall"`，不删除 cask 数据（不用 `zap`）；`autoUpdate` 保持 false，升级走显式 `brew update` / `brew upgrade`。**移除条件**：需要保留手工安装包时改为 `none`，并接受 Homebrew 漂移。

## 桌面显示、NVIDIA 与串流

- **NVIDIA EGL 拿不到硬件加速**：glvnd 不会自动搜索 NVIDIA 的 Wayland/X11/GBM 外部平台；`nvidia-base.nix` 必须同时设置 `__EGL_EXTERNAL_PLATFORM_CONFIG_DIRS=/run/opengl-driver/share/egl/egl_external_platform.d` 与 `EGL_PLATFORM=wayland`，缺一则 EGL 落回 Mesa llvmpipe。**移除条件**：glvnd 或 nixpkgs 提供默认路径/选项。
- **niri NVIDIA 显存泄漏**：`nvidia-base.nix` 通过 NVIDIA application profile 给 niri 设置 `GLVidHeapReuseRatio = 0`，限制空闲 buffer pool。**移除条件**：NVIDIA 或 niri 修复泄漏。
- **NVIDIA open 模块 S3 唤醒卡死黑屏**：620.73.04/620.85.02 的内核 suspend notifier 在唤醒时卡在 `nv_drm_suspend_resume` → fbcon → DP InfoFrame 的 GSP RPC 等待，`systemd-sleep` 持锁不退、整屏黑（挂起端另有 `_memdescAllocInternal` `NV_ERR_NO_MEMORY`）；`hosts/desktop/nvidia.nix` 设 `powerManagement.kernelSuspendNotifier = false` + `hardware.nvidia.moduleParams.nvidia.NVreg_UseKernelSuspendNotifiers = 0` 改回 `/proc` + `nvidia-suspend/resume/hibernate` 服务（nixpkgs 对 open 且 ≥595 默认 true，不能删行；false 时也不注入 `=0`，驱动默认值仍是 1，必须显式写 0，否则 `/proc/driver/nvidia/suspend` 不出现、`nvidia-sleep.sh` 直接 exit 0）。laptop（Pascal）保持 `open = false`。**移除条件**：NVIDIA 修复该 S3 唤醒回归后改回 `true` 并实测正常，删除本条。
- **显示器冷启动 EDID 自愈**：NVIDIA 在 HPD 边沿读到 stub EDID（只剩 640x480）并缓存；`hosts/desktop/edid-reprobe.nix` 在 DDC 就绪后把面板完整 EDID 写入连接器 debugfs 的 `edid_override`，断开时复位。面板映射必须与 `hosts/desktop/default.nix` 一致，换屏或换固件后重新生成 `hosts/desktop/edid/*.bin`；`ddcutil` 在系统单元中必须带 `--disable-dynamic-sleep`（无 `HOME`）。**移除条件**：NVIDIA 不再缓存首次读到的 stub EDID。
- **混合缩放把 X11 应用压到最小 scale**：xwayland-satellite 只支持单一全局缩放并取所有输出的最小值；`hosts/desktop/default.nix` 因此把 DP-3 设为 1.2（DP-2 1.5、DP-1 2.0），避免 `Xft.dpi` 落到 96。改回不一致后需重启 satellite。Steam 桌面 UI 另由 `STEAM_FORCE_DESKTOPUI_SCALING` 按 `mySystem.desktop.scale` 注入（走 `extraProfile`，`extraEnv` 会被 `buildFHSEnv` 丢弃）。**移除条件**：satellite 支持 per-output 缩放。
- **KWin 6.8 在 NVIDIA 上直扫闪烁**：`plasma.nix` 的 `plasma-kwin_wayland` drop-in 设 `KWIN_DRM_NO_DIRECT_SCANOUT=1` 强制合成；必须同时 `enableDefaultPath = false`，否则最小 PATH 让 KWin 找不到 Xwayland 而黑屏。**移除条件**：KDE bug 527184 修复。
- **KWin 快速平铺没有间距**：KWin 6.8 把 quick tile 的 padding 固定为 0；`kwin-tile-gaps.nix` 用 KWin 脚本在 tile 变化时设为 8px（外缘 8、相邻合计 8）。**移除条件**：KWin 提供配置项或上游修复。
- **Sunshine 无原生虚拟输出**：Niri 26.04 不支持虚拟输出，desktop 用 `DP-1` + 合成 EDID（2800x1752@120）顶替；不用 `video=DP-1:e` 常开，改由 Sunshine 用户服务启动时向 `/sys/class/drm/card*-DP-1/status` 写 `on` 强制连接、停止写 `off`，udev 规则把 status 交给主用户（避免常驻虚拟屏与 Plasma 下自动启动失败重试）；Sunshine 固定 `capture=wlr`、`encoder=nvenc`，用户服务需 `LD_LIBRARY_PATH=/run/opengl-driver/lib` 才能加载 `libcuda.so.1`，启动前用 Niri IPC 确认 DP-1 已启用且模式正确。**移除条件**：niri 支持原生虚拟输出。
- **Sunshine 系统托盘导致 RTSP 启动死锁**：`system_tray = "disabled"` 规避上游 #2778。**移除条件**：上游修复该 issue。
- **SPICE 3D 在本机 NVIDIA 专有驱动上必然黑屏**：QEMU 无法把客户机 virgl 的 dma-buf 导入 NVIDIA 专有 EGL，SPICE display 通道不建立；`cgroup_device_acl` 不是解药。可行路径只有客户机内抓屏（如 wayvnc）、Mesa/nouveau、VFIO，或普通 `virtio-vga` + 软件渲染。spice-gtk 客户端在 NVIDIA EGL Wayland 上还会崩溃，`omarchy-vm` 只给 viewer 设置 `__EGL_VENDOR_LIBRARY_FILENAMES=${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json`（只用于客户端，QEMU 服务端不能用）。**移除条件**：NVIDIA EGL 支持该 dma-buf 导入，且 spice-gtk 修复客户端崩溃。
- **niri 下 KDE/Qt 应用字体与 UI 偏小**：niri 会话使用 `QT_QPA_PLATFORMTHEME=gtk3`，由 qtbase 自带的 `libqgtk3.so` 读取 GTK 的 12pt 字体与 WhiteSur；不要改成 adwaita，nixpkgs 的 adwaita-qt 只有 QStyle，Qt 会静默回退到 Sans Serif 9pt。**移除条件**：adwaita-qt 提供 platformtheme 插件（非必需）。
- **niri 登录首帧空窗与 Noctalia 首张壁纸过渡**：`layout.kdl` 固定 `background-color` 为 `#242424`（`shell.backdrop`）垫底，`overview.kdl` 仍由 `theme-apply` 按亮暗切换；Noctalia 设 `wallpaper.transition_on_startup = false`（运行时 state 会覆盖，必要时执行 `noctalia msg config-set wallpaper.transition_on_startup false`）。**移除条件**：Noctalia/Niri 启动顺序能保证首帧无空窗，且不再需要禁用启动过渡。
- **SDDM+fish 登录时 niri-session 二次启动 login shell**：SDDM 已用 fish 登录 shell 导出会话环境，`niri-session` 又 exec 一次；`niri/default.nix` 仅在 SDDM 启用、会话标记为 `niri:user:wayland` 且 `SHELL` 为 fish 时跳过，TTY 和其它 shell/会话保持原行为。**移除条件**：niri 上游在显示管理器已准备环境时不再重跑 login shell。

## Plasma 与输入法

- **SDDM WhiteSur 主题缺 KDE QML 依赖**：主题 import `org.kde.plasma.components/extras`、`org.kde.breeze.components`、`plasma5support`、`kirigami` 与 `Qt5Compat.GraphicalEffects`；`sddm.nix` 把它们放进 `extraPackages`，由 wrapper 拼进 greeter 的 `NIXPKGS_QT6_QML_IMPORT_PATH`。上游把电源/重启图标写死为 `/usr/share/sddm/themes/WhiteSur`，`pkgs/whitesur-sddm-theme` 打包时 sed 到 store 路径；Plasma 6.8 删除的 `VirtualKeyboardLoader` 由 `pkgs/sddm-virtualkeyboard` 以本地 QML 类型补回。**移除条件**：上游改用标准资源路径、精简依赖并适配新版 Breeze 组件。
- **SDDM WhiteSur 跨屏壁纸与启动模糊**：`Main.qml` 每屏 `Repeater` 的固定 `geometry` 与视图不同步（旧主题在 4K 缩放 1.6→1.5 实测露白），`WallpaperFader` 动态模糊拖慢首帧；`pkgs/whitesur-sddm-theme` 保留每屏一项，改 `anchors.fill: parent` 并换成静态深色遮罩（新版铺满；跨屏输入卡顿未在真机验证）。**移除条件**：上游修复 `screenModel` 布局并移除动态壁纸模糊。
- **SDDM 登录光标**：`GreeterEnvironment` 按逗号拆分，不能用空格拼接；`sddm.nix` 由 `[Theme]` 提供光标名称与尺寸，并在额外变量中单独传 `XCURSOR_PATH` 与 KWin 的 layer-shell 设置。**移除条件**：默认搜索路径能找到 Bibata 后可去掉显式路径。
- **Plasma 注销后 XDG autostart 抢跑导致会话恢复崩溃**：`plasma-shutdown` 未停 `graphical-session.target`，下一次登录的 autostart 在 KWin 建出 Wayland socket 前启动；`plasma.nix` 给 `graphical-session.target` 加 `PartOf=plasma-workspace.target`，注销时随 workspace target 一起停。**移除条件**：KDE bug 527660 修复。
- **Plasma 登录时 KWin 反复重启（`cannot open display`）**：niri 子进程的 `QT_QPA_PLATFORMTHEME=gtk3` 被导入 systemd user manager 后跨会话残留，`startplasma` 再同步给 `plasma-kwin_wayland`，KWin 加载 `libqgtk3.so` 因无 display 退出；`plasma.nix` 用 `/etc/xdg/plasma-workspace/env/10-qt-platform-theme.sh` 导出空值覆盖，并在 KWin 单元兜底清空。**移除条件**：会话间不再共享 systemd user manager 环境，或 KWin 忽略该变量。

- **多会话默认会话冲突**：niri 与 Plasma 模块都以 `mkDefault` 声明 `services.displayManager.defaultSession`；`plasma.nix` 在启用 Plasma 时用普通赋值 `"plasma"` 覆盖。**移除条件**：上游改为可合并声明，或不再同时启用两个会话。
- **Plasma 下 fcitx5 只剩英文**：KWin 只承认由自己 `startSession` 拉起、带专用 `WAYLAND_SOCKET` 的输入法实例；`plasma.nix` 覆盖 `/etc/xdg/autostart/org.fcitx.Fcitx5.desktop`，KDE 会话退出 0 交给 KWin，其他会话 `exec fcitx5`。重新登录后由 KWin 拉起。**移除条件**：KWin 允许外部 autostart 绑定 input-method-v2。
- **fcitx5 候选窗 1px 缝**：classicui 使用 `pkgs/fcitx5/nine-slice-align.patch`，把 `sizeHint()` 宽高向上对齐 4 逻辑像素，使 resize/repaint 的逻辑→设备取整往返可逆。补丁不新增符号、ABI 不变，`inputs.msime` 的插件仍与系统 fcitx5 同源。**移除条件**：上游修复 fractional scaling 下九宫格切线。
- **Plasma 与 Home Manager 争用 GTK2 配置**：Plasma 的 GTK 同步会替换 `~/.gtkrc-2.0`；`themes/default.nix` 在启用 Plasma 的主机将 `gtk.gtk2.enable` 设为 false。**移除条件**：Plasma 不再重写该文件。
- **Plasma 注销界面读 shell 包，不是 LookAndFeel 包**：`logout-greeter` 读取 `Plasma/Shell` 的 `contents/logout`；`kde-appearance.nix` 构造 plasma-desktop 的完整 shell 副本并软链到 `~/.local/share/plasma/shells/org.kde.plasma.desktop`。不能把同名 logout 文件塞进系统 profile，`buildEnv` 的同名文件碰撞只会保留一个。**移除条件**：上游改从 LookAndFeel 读取或提供独立注销主题配置。
- **WhiteSur-kde 快照缺注销界面**：nixpkgs 钉的版本早于上游加入 `contents/logout` 的提交；`pkgs/whitesur-kde` 将 `src` 覆写为含该目录的 `cf4df59` 快照（`unstable-2026-08-07`）。**移除条件**：nixpkgs 的 whitesur-kde 升到该快照之后。
- **WhiteSur 注销界面白字压浅色桌面**：上游 `Logout.qml` 用浅色壁纸且文字为 Kirigami 近白色；`kde-appearance.nix` 在背景 `Image` 后插入 `black`/0.62 遮罩。**移除条件**：上游自带可读的深色背景。
- **WhiteSur 默认桌面主题是白字版**：默认 `WhiteSur` 是白字/深色变体，配浅色配色后系统菜单白字压白底；`kde-appearance.nix` 只应用黑字 `WhiteSur-alt`，配色仍用 `WhiteSur`。**移除条件**：上游默认主题跟随配色方案。
- **Kvantum 全局样式让 Kirigami/QML 白字压白底**：HM 的 `qt.style.name` 会导出全局 `QT_STYLE_OVERRIDE=kvantum`；`themes/default.nix` 将其设为 `null`，niri 使用 `QT_QPA_PLATFORMTHEME=gtk3`。Plasma 侧由 `kde-appearance.nix` 写 `kdeglobals [KDE] widgetStyle=kvantum` 并配 WhiteSur 浅色。**移除条件**：Kvantum 修复 Kirigami 配色，或删除 Kvantum 主题栈。
- **KDE/Niri 光标尺寸与 Bibata 36 档**：KDE 以 `kcminputrc` 为真源（`kde-appearance.nix` 写 24 逻辑像素，1.5× 下物理 36），NixOS 不再全局注入 `XCURSOR_*`；niri 从 `cursor.kdl` 导出 24。Bibata 上游没有 36px，`overlays/default.nix` 给 `bibata-cursors` 补 36 档。微信在 Plasma 下固定 `XCURSOR_SIZE=36`，在 Niri 下继承 24。**移除条件**：Bibata 自带 36px 档位且微信改用 Wayland 后端。
- **微信窗口内光标退回原始箭头**：xwayland-satellite 的 XSETTINGS 没有 `Gtk/CursorThemeName`，Qt5 把空主题交给 libXcursor 后回落到字面量 `default`；`themes/default.nix` 把 Bibata 目录软链到 `~/.local/share/icons/default`。**移除条件**：satellite 写 `Gtk/CursorThemeName`，或微信改用 Wayland。
- **GTK4 主题 switch 告警**：WhiteSur 的 `switch { font-size: 0 }` 让 GtkImage 基线算出 `G_MININT`；`themes/variants.nix` 在 `gtk4UserCss` 末尾把字号覆盖为 `1px`。**移除条件**：WhiteSur 改掉该规则。

## 应用与窗口

- **微信输入框文字偏细**：Qt 5.15 静态版不做 stem darkening，且 nixpkgs 的 Noto Sans CJK 是可变字体（Qt5 索引落到 Thin）；微信 wrapper 用专用 `FONTCONFIG_FILE` 指向 `noto-fonts-cjk-sans-static`，并 reject VF Noto 与 PingFang。重建后只需重开微信。**移除条件**：微信改用 Wayland，或 Qt5 修好 VF named-instance 索引。
- **微信一登录就铺满整屏**：xwayland-satellite 把「尺寸等于某块输出」的窗口判成全屏；`windowrules.kdl` 给微信加 `open-fullscreen false`，保住浮动规则。satellite 日志仍会打印 `fullscreen: true`，那是客户端请求，不代表拦截失效。**移除条件**：satellite 去掉该启发式，或微信改用 Wayland。
- **Noctalia 窗口截图在 niri 上不可用**：需要 `ext-image-copy-capture-v1` 与 `ext-foreign-toplevel-image-capture-source-manager-v1`，niri 26.04 未实现；`niri-screenshot-window` 先用 niri 自带 `screenshot-window` 截到临时文件，再交给 Noctalia 标注器。**移除条件**：niri 实现上述协议。
- **mpv 窗口被撑成视频宽高比**：默认 `keepaspect-window=yes` 会让 niri 按视频比例放大窗口；`mpv.conf` 设 `keepaspect-window=no`，窗口保持 niri 给的尺寸并在内部留黑边。**移除条件**：niri 约束窗口高度，或 mpv 提供仅收缩选项。
- **思源 3.8.2 在 Electron 45 下网页粘贴无反应**：Electron 45 将 `clipboard.readText()` 改为 Promise，思源仍同步调用；网页同时提供 HTML+文本时正文 Ctrl+V 无反应。`productivity.nix` 包级 override 固定到实测通过的 `electron_43`。**移除条件**：思源适配 Electron 45 的异步剪贴板 API。
- **Obsidian 内置更新器黑屏**：更新器下载的 asar 优先于 store 版本加载，绕过 nixpkgs 补丁并与旧 V8 Code Cache 混用，渲染进程报 `webFrame is not a function`；`productivity.nix` 关闭 `disable` 初值与赋值，并去掉启动时优先加载下载 asar 的分支。升级只走 nixpkgs。**移除条件**：nixpkgs 提供关闭更新器的打包开关。
- **Pulse 的 App 图标按 `/proc/<pid>/exe` basename 查表**：Nix wrap 改名后 Ghostty、CLion、Zen、Typora、腾讯会议以及无桌面条目的 niri、Noctalia、FlClashCore、magpie-bun 全变成齿轮；`utilities.nix` 用 `NoDisplay=true` 的 `pulse-alias-*` 条目补齐查表。**移除条件**：Pulse 改按 `app_id` / `StartupWMClass` 或进程名回退。
- **预编译 Go 包不能用默认 patchelf**：pulse 与 dalibre 使用 `patchelfUnstable`，否则 PHDR/DYNAMIC 被挪进只读 `PT_LOAD`，启动在 `dl_main` 段错误。**移除条件**：nixpkgs 默认 patchelf 升到 0.18+。
- **自维护包只发 1024x1024 图标**：hicolor 的 `index.theme` 不列 1024 目录，只装该尺寸会表现为「没有图标」；pulse 与 dalibre 都生成 16–512 标准尺寸并保留 1024。**移除条件**：hicolor 收录 1024，或上游改发标准尺寸。
- **aagl 的 Nixpkgs release 校验与 master 不匹配**：`modules/nixos/desktop/anime-games.nix` 关闭 `aagl.enableNixpkgsReleaseBranchCheck`；本仓库 nixpkgs 跟踪 master（27.05），超前于 aagl 最新 release 分支（26.11），检查必然告警。**移除条件**：aagl 提供匹配 master 的分支，或仓库不再跟踪 master。
- **aagl 启动器需 Cachix 缓存**：`modules/nixos/desktop/anime-games.nix` 把 `inputs.aagl.nixConfig` 并入 `nix.settings`（`ezkea.cachix.org`），否则 Rust 启动器与 FHS 环境要本地编译。**移除条件**：上游把缓存并入 nix-community 或 nixpkgs 收录。
- **store 只读导致应用内更新/自启失效**：dalibre、MDM 的「检查更新」会写回自身目录，必然失败；MDM 与 magpie 的「登录自启」写绝对 store 路径，升级被 GC 后失效。升级改 `pkgs/<name>` 的 version/hash；自启由 HM 声明，`Exec` 用 PATH 命令名。**移除条件**：不需要，这是 store 只读的固有约束。
- **GiliGili 自带库与 xkbcommon 数据路径**：AppImage 自带 libmpv、libva、OpenSSL、libxkbcommon 等，`pkgs/giligili` 保留其 `usr/lib` 而不放进 `buildInputs`（避免被 nixpkgs 同名库顶替）；自带 libxkbcommon 默认找 `/usr/share/X11/xkb` 与 `/usr/share/X11/locale`，wrapper 用 `XKB_CONFIG_ROOT`、`XLOCALEDIR` 指到 xkeyboard-config / libx11。**移除条件**：上游改为链接系统库，或 nixpkgs 提供 AppImage 布局的打包辅助。
- **FlClash 自启与存活**：`media.nix` 用 systemd 用户服务（`Restart=on-failure`、`TimeoutStopSec=15s`）替代固定 `Restart=no` 的 xdg-autostart，每 30 秒检查 GUI/core 与 `mySystem.proxy.port`（用 `timeout` + `/dev/tcp` 做 TCP 探活，避免 `ss` 把 virbr0 等其它监听误判为代理存活）；应用内 `autoLaunch` 必须关闭，否则会各拉起一个实例。**移除条件**：上游自带可靠自愈，且不再写绝对 store 路径。
- **magpie 桌面项与自启写死绝对 store 路径**：`utilities.nix` 托管 `~/.local/share/applications/magpie.desktop`（`Exec=${pkgs.magpie}/bin/magpie`），并用 `xdg.autostart` 写 `Exec=magpie tray`；不要改用 `xdg.desktopEntries`，它写进 profile 会被 `XDG_DATA_HOME` 的旧文件盖掉。**移除条件**：上游不再把绝对路径钉进 `Exec`。
- **magpie 播放含 `<video>` 的页面时 WebKit 崩溃**：WebKitGTK 需要 GStreamer 的 `autoaudiosink`，缺插件目录会在创建 audio sink 时 `RELEASE_ASSERT`；包内把 gstreamer + gst-plugins-base/good 带进闭包，并在 Go `init` 写 `GST_PLUGIN_SYSTEM_PATH_1_0`（不用 wrapper，避免改 `os.Executable()`）。**移除条件**：Wails 或 webkitgtk 自动接线。
- **Godwit（FHS）内 WebKitWebProcess 切换邮件/渲染正文崩溃**：WebKitGTK 沙箱只 `--ro-bind /etc /etc`、不挂 `/.host-etc`，buildFHSEnv 的 `/etc/fonts -> /.host-etc/fonts` 在沙箱内悬空，fontconfig 缺泛型别名，Skia `lastResortFallbackFont` 拿到空 `FontPlatformData` 触发 `RELEASE_ASSERT`（SIGABRT）；`pkgs/godwit` 把宿主 `/etc/fonts` ro-bind 到 `/etc/fonts-host`，并用 store 内 `FONTCONFIG_FILE` 包装配置 include 它。**移除条件**：WebKitGTK 或 buildFHSEnv 在沙箱内正确处理 `/etc/fonts` 符号链接。
- **magpie 托盘白鸟/发虚**：KDE 下 `xdg-desktop-portal` 可能晚于 `magpie tray` 启动，启动时一次性读取 `color-scheme` 失败会画成白图标且 portal 不会补发变更；`pkgs/magpie` 注入 `nixportalwait.go`，portal 上线后重读并重设图标。**移除条件**：上游自行处理 portal 晚起。
- **VSCode 内置 Copilot 的 tgrep 段错误**：static-PIE 被 nixpkgs 的 auto-patchelf 注入 RPATH 后自举重定位失效；Linux 下 `vscode.nix` 用 `--disable-extension GitHub.copilot-chat`，不使用 HM `userSettings`（会与 Settings Sync 冲突）。**移除条件**：auto-patchelf 识别 `ET_DYN`，或 VSCode 修复该二进制。
- **Electron 应用从 agent shell 启动会退化成 Node**：harness 导出 `ELECTRON_RUN_AS_NODE=1`；`pkgs/folo` 的启动器在 exec 前 `unset`。**移除条件**：不需要，这是 Electron 的环境变量语义。
- **Moonlight 在黑边仍捕获键盘**：绝对鼠标模式下上游把 letterbox 当捕获区；`pkgs/moonlight-qt/video-keyboard.patch` 将捕获限制在视频区域。**移除条件**：上游修复后可移除补丁并恢复 `pkgs.moonlight-qt`。
- **Transel 原生 Wayland 窗口的快捷键失效**：应用内全局热键只有 X11 后端；`pkgs/transel/wayland-actions.patch` 提供 `transel --action translate|input|ocr|settings`，由 Niri 绑定调用。**移除条件**：上游支持 Wayland 热键或提供等效动作接口。
- **Transel 翻译弹窗在 Niri 下偏移**：GPUI 会把 Floating 窗口附着到焦点设置窗口（隔离实测水平偏移 304px）；`pkgs/transel/wayland-actions.patch` 的 `window.rs` 部分对 Niri 会话改用 `WindowKind::Normal` 并保留专用标题 `Transel 翻译`，Niri 依据该标题浮动居中。**移除条件**：上游能让 Niri 独立识别无父窗口的翻译弹窗。

## 字体、工具链与嵌入式

- **PSI / iowait 被 io_uring 虚高**：`io_cqring_wait` 把等 timer/poll 的线程也记成 io-wait，使 `/proc/stat` 的 `iowait`、`procs_blocked` 与 `io.pressure` 整体虚高；`ghostty.nix` 将 `async-backend` 改为 `epoll` 规避。**移除条件**：上游默认带 `IORING_ENTER_NO_IOWAIT` 后可恢复 `auto`。

- **fontconfig 家族兜底必须用 append**：`locale.nix` 用 `mode="append" binding="weak"`；`prepend` 会把请求家族整个顶掉，界面会渲染兜底字体。**移除条件**：不需要，这是 fontconfig 语义的固定约束。
- **Ghostty 不读 fontconfig 的 hinting 设置**：Ghostty 使用自己的 FreeType 加载标志；`ghostty.nix` 显式设 `freetype-load-flags = no-hinting,no-force-autohint,no-monochrome,no-autohint,no-light`，避免 autohint 重新对齐特意选择的 `-unhinted` Maple Mono。该键对 macOS 的 CoreText 无效但无副作用。
- **Ghostty 着色器动画不要设为 always**：默认 `true` 只动画焦点终端；`always` 会让每个 surface 空闲时也按刷新率跑着色器，4K@150Hz 下明显耗 CPU/GPU。保持默认即可。
- **HM profile 同名文件冲突**：`gcc-arm-embedded` 与主机 gcc/gdb 的 `jit-reader.h`、man 手册冲突，`embedded.nix` 用 `lib.setPrio 11` 让主机工具链胜出；`sdcc` 与 gdb 的 `ctf-spec.info` 冲突，用 `lib.setPrio 12` 让 gdb 副本胜出。**移除条件**：nixpkgs 拆分这些包的附带文件。
- **mason.nvim 默认把自带 bin 前置到 PATH**：会盖掉 Nix 提供的 gopls/nil/pyright；`lsp-from-nix.lua` 设 `PATH="append"`，Nix 优先、mason 只兜底 DAP adapter 与 linter。**移除条件**：这些 adapter/linter 都有 Nix 包后改 `skip` 并移除 mason。
- **LazyVim 前端 lang extra 的 tsserver 插件只查 Mason 目录**：`lang.astro/svelte/angular` 用 `LazyVim.get_pkg_path` 在 mason 目录找插件；`lsp-from-nix.lua` 不启用这些 extra，改从 `exepath` 反查 `lib/node_modules` 后手动挂给 vtsls。**移除条件**：上游 `get_pkg_path` 支持 PATH，或 nvim-lspconfig 原生配置这些插件。
- **EIDE 的 .NET 构建器缺 dotnet 与 `/bin/bash`**：EIDE 3.27.x 的 `unify_builder.dll` 目标框架为 `net6.0`，输出 hex 时又硬编码 `/bin/bash`；`embedded.nix` 安装 `dotnet-runtime_6`，`core/default.nix` 放行 insecure 并补 `/bin/bash` 链接。**移除条件**：EIDE 不再依赖 .NET 6 且改用 `/bin/sh`。
- **MCU 的 USB 规则不覆盖串口子设备**：`SUBSYSTEM=="usb"` 只改 `/dev/bus/usb/...`，内核创建的 `/dev/ttyUSB*` / `/dev/ttyACM*` 默认归 `dialout`；`mcu.nix` 另写 `SUBSYSTEM=="tty", ATTRS{idVendor}=="...", GROUP="users", MODE="0660"`（复数的 `ATTRS{}` 沿父设备链上溯）。**移除条件**：不需要，usb 与 tty 两层各管各的。
- **路由器 DNS 对无 AAAA 域名慢 2.5-3s**：路由器对 NODATA 响应慢，且 RA 通告的 `fe80::1` 不响应；NM 的 `[connection]` 默认值不支持 `ignore-auto-dns`（启动日志 `unknown key`）。desktop 需对当前连接执行 `nmcli connection modify <连接> ipv4.dns "223.5.5.5 119.29.29.29" ipv4.ignore-auto-dns yes ipv6.ignore-auto-dns yes`，该设置只在本机 NM profile，重建/换机需重做；其余设备走 Tailscale 管理台 nameserver + split DNS。**移除条件**：光猫代理对无 AAAA 域名能在 100ms 内回 NODATA。
- **WinApps（Windows 应用接入桌面）**：libvirt 后端，接入层 `modules/home-manager/gui/desktop/linux/winapps.nix`，装机盘 `pkgs/windows-vm-media`；RDP 密码放本机 `~/.config/winapps/rdp-pass`（0600，不进 store），探针走 libvirt `<hostdev>` 直通，用 `winapps-usb attach/detach <vid:pid>` 谁用谁拿。本地化 Windows 必须用 `WINAPPS-SETUP.bat` 放行 RDP；直通期间设备仍在 `lsusb` 里，归属看 `/dev/ttyUSB*` 或 `winapps-usb`。完整步骤见 `docs/winapps.md`。
- **关闭 Windows VM 时 SDL FreeRDP 弹 `ERRINFO_RPC_INITIATED_DISCONNECT`**：上游 SDL 客户端默认 `+sdl-connection-dialog`，把正常关机的服务端主动断开显示为连接进度与错误对话框；`winapps.nix` 在 Wayland 且存在 `sdl-freerdp` 时给 `RDP_FLAGS_WINDOWS` 加 `-sdl-connection-dialog`，仅影响 `winapps windows` 模式。**移除条件**：上游不再为正常断开显示该对话框，或默认关闭它。
- **WinApps 启动后固定等待拖慢就绪**：上游在 3389 首次可连后仍固定 `sleep 10`，且探测间隔 5 秒；`winapps-boot.patch` 改为每秒探测、同一地址连续 2 次可达（首次成功后再等约 1 秒）才继续，失败或换地址重计，保留 `BOOT_TIMEOUT` 与通知。**移除条件**：上游按连续探测判断就绪。
- **客户机使用宿主代理**：`proxy-vm.nix` 在 virbr0 上把 IPv4 TCP 重定向到 redsocks，DNS 劫持到 mihomo 的 1053，并 DROP UDP/443 迫使 QUIC 回落 TCP；redsocks 使用 `type = "socks5"`（`http-connect` 在 libevent 2.1 上永不转发），只监听网桥地址。`exposeToVms` 用 socat 暴露到 `192.168.122.1` 供手动配置，二者可并存；不要开 mihomo 的 allow-lan，也不要用 route_localnet + nftables DNAT。**移除条件**：mihomo 提供可声明管理的 tproxy/redir 端口，或改用支持 UDP 的 tun2socks。
