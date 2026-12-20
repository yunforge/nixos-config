# WinApps（libvirt + FreeRDP RemoteApp）

在 Niri / Plasma 桌面上把 Windows 虚拟机里的程序当**原生窗口**使用（Keil、串口/烧录
工具、Office 等）。虚拟机需要手工安装一次，其余接入配置由仓库托管。

| 位置 | 职责 |
| --- | --- |
| `modules/home-manager/gui/desktop/linux/winapps.nix` | `winapps` 包、`winapps.conf`、askpass、`winapps-usb` |
| `modules/nixos/virtualization/default.nix` | libvirt、QEMU、TPM、USB 自动直通（`usbPassthrough`） |
| `hosts/desktop/default.nix` | desktop 常驻装机盘 `windows-vm-media` |
| `modules/nixos/networking/proxy-vm.nix` | 客户机访问宿主代理（透明或手动） |
| `pkgs/windows-vm-media/` | 装机 ISO：virtio-win 驱动 + 上游 oem 脚本 + 本仓库的防火墙修正 |

> **安全**：Windows 账户密码写入 `~/.config/winapps/rdp-pass`（权限 `0600`），由
> `winapps-askpass` 读取。不要把它写进命令行、提交到仓库或粘到聊天里；该文件不会进入
> nix store，也不应由 Nix 管理。

## 安装步骤

laptop 等按需主机应用配置前先查运行中和持久配置里的 CDROM：

```bash
virsh -r -c qemu:///system domblklist RDPWindows
virsh -r -c qemu:///system domblklist --inactive RDPWindows
```

1. 应用系统配置（workstation 角色已默认启用虚拟化与客户机代理）。下面命令仅作
   desktop 示例，其他主机替换主机名，需要装机盘时见下文「装机盘：desktop 常驻，
   其他主机按需」：

   ```bash
   # desktop 示例
   sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop
   ```

2. 用 virt-manager 创建 Windows 虚拟机（名称须与 `myHome.gui.winapps.vmName` 一致，
   默认 `RDPWindows`）。
3. 安装 Windows 11 **Pro / Enterprise**，装驱动与 guest tools，运行装机盘里的
   `WINAPPS-SETUP.bat`，然后重启。
4. 在 Linux 侧写入 Windows 账户密码。
5. 运行 `winapps-setup --user` 扫描已装程序并生成应用入口。

### 装机盘：desktop 常驻，其他主机按需

desktop 常驻 `windows-vm-media`，因为现有 `RDPWindows` 的 CDROM 仍指向
`/run/current-system/sw/share/windows-vm-media/windows-vm-media.iso`。该路径随系统
切换，包移除后新系统里就没有它，常驻代价约 840 MB。

其他主机需要安装或重装 Windows 时按需构建，并用独立 GC root 保留介质，避免覆盖
工作树里已有的 `result`：

```bash
mkdir -p ~/.local/state
nix build --out-link ~/.local/state/windows-vm-media-root --print-out-paths .#windows-vm-media
```

输出形如 `/nix/store/...-windows-vm-media`，在 virt-manager 的 CDROM 设备里选择该
绝对路径，再加 `/share/windows-vm-media/windows-vm-media.iso`。如果该链接已被现有
VM 使用，升级时换独立链接名，不要覆盖同一个 root。

旧系统或旧 store 路径的 GC root 都保不住 `/run/current-system/...`，切换后该路径
指向新系统。若 VM 仍引用它，先在 virt-manager 或 `virsh change-media` 中弹出，或
改挂新的绝对 store 路径并保留其 GC root，也可在对应主机继续声明
`pkgs.windows-vm-media`。还有引用时不要删除或覆盖这个 root。

## 前置条件

| 项 | 要求 |
| --- | --- |
| 虚拟化 | CPU 支持 VT-x/AMD-V；`mySystem.virtualization.enable = true`（工作站角色默认开启） |
| 磁盘 | 建议 ≥ 64 GB；VM 磁盘默认放在 `/var/lib/libvirt/images` |
| Windows | **Pro / Enterprise**；Home 没有 RDP 服务端，RemoteApp 不可用 |
| 账户 | 必须设置**密码**；空密码账户不能通过 RDP 登录 |
| 网络 | 客户机从 libvirt 默认网络获取 `192.168.122.x`；代理见下文「客户机上网」 |
| 装机盘 | desktop 为 `/run/current-system/sw/share/windows-vm-media/windows-vm-media.iso`。其他主机按需构建，见上文 |

## 创建虚拟机（virt-manager）

打开 `virt-manager`（连接 `qemu:///system`），新建虚拟机：

| 步骤 | 选择 |
| --- | --- |
| 安装来源 | 本地安装介质，选 Windows 11 ISO，勾选自动检测 |
| 内存 / CPU | 建议 ≥ 8192 MiB / 4 vCPU |
| 存储 | 建议 ≥ 64 GB，qcow2 |
| 名称 | `RDPWindows`（或与 `vmName` 一致） |
| 安装前 | 勾选「在安装前自定义配置」 |

在自定义配置里确认：

1. **Overview**：Chipset = **Q35**，Firmware = **UEFI x86_64 ... secure**。
2. **Add Hardware → TPM**：类型 **CRB**，版本 **2.0**（Windows 11 必需）。
3. **Add Hardware → Storage**：设备类型 **CDROM device**，选择上面的装机盘 ISO。
4. 磁盘与网卡都用 **virtio**。安装 Windows 选择磁盘时点「加载驱动程序」→ 浏览光盘
   `amd64\w11`；装完进入桌面后运行光盘根目录的 `virtio-win-guest-tools.exe`。
5. 可选：**Add Hardware → Channel**，设备名 `org.qemu.guest_agent.0`，便于宿主机用
   `virsh qemu-agent-command` 查询客户机。
6. 可选：**Boot Options** 勾选「主机启动时启动虚拟机」。不勾也可以，`winapps` 启动
   应用时会自动 `virsh start`。

## 安装 Windows 与 Windows 侧收尾

1. 安装 **Windows 11 Pro / Enterprise**。建议使用带密码的本地管理员账户；若被迫使用
   微软账户，装完后新建一个带密码的本地账户供 RDP 使用。
2. 确认网络正常：`ipconfig` 能拿到 `192.168.122.x`。
3. 运行光盘根目录的 `virtio-win-guest-tools.exe`，安装 virtio 驱动与 QEMU Guest Agent，
   然后重启。
4. 以管理员身份运行光盘根目录的 **`WINAPPS-SETUP.bat`**：
   - 先调用上游 `oem\install.bat`，导入 RemoteApp/RDP 注册表项，关闭 RemoteApp 程序
     白名单，并创建时钟同步、网络配置清理计划任务；
   - 再运行 `winapps-fix-rdp.ps1`，按**组资源 ID** 和**端口号**启用 3389 防火墙规则，
     必要时创建 `WinApps RDP 3389 (any profile)`。上游按英文显示名
     `Remote Desktop` 启用规则，在中文 Windows 上匹配不到「远程桌面」，会导致端口被
     DROP；本脚本不依赖显示语言。
5. 重启 Windows。脚本成功时应打印：

   ```text
   TermService = Running
   TCP    0.0.0.0:3389    0.0.0.0:0    LISTENING
   ```

6. 在宿主机验证端口：

   ```bash
   IP=$(virsh -c qemu:///system domifaddr RDPWindows | awk '$3 == "ipv4" {print $4; exit}' | cut -d/ -f1)
   timeout 5 bash -c "echo > /dev/tcp/$IP/3389" && echo "RDP OPEN" || echo "RDP CLOSED"
   ```

## Linux 侧接入

### 写入 Windows 密码

密码不是 PIN。Windows 登录界面的 6 位 PIN 对 RDP 无效，必须使用账户密码。
`winapps.conf` 使用 `RDP_ASKPASS`，FreeRDP 通过 `~/.local/bin/winapps-askpass` 读取该文件，
因此密码不会出现在命令行或日志中。

在 Bash 或 Fish 里运行同一段 bash 子 shell：

```bash
bash -c '
set -eu
IFS= read -rsp "Windows 账户密码: " pw || { echo "读取失败，密码文件未修改" >&2; exit 1; }
[ -n "$pw" ] || { echo "密码为空，密码文件未修改" >&2; exit 1; }
mkdir -p ~/.config/winapps
install -m 600 /dev/null ~/.config/winapps/rdp-pass
printf "%s" "$pw" > ~/.config/winapps/rdp-pass
unset pw
'
```

文件缺失时，`nixos-rebuild switch` 会打印提示。默认用户名是 `mengw`；如 Windows 账户名
不同，修改 `myHome.gui.winapps.windowsUser` 后重建。

### 扫描并生成应用入口

```bash
winapps-setup --user
```

向导会检查配置、依赖、VM 状态、IP、3389 和 RDP 连通性，然后扫描 Windows 已装程序。
扫描期间会暂时断开现有 RDP 会话（`tsdiscon`），virt-manager 控制台可能显示锁屏，属正常。

会出现两个菜单：

| 菜单 | 建议 |
| --- | --- |
| 官方支持应用 | 选 `Choose specific...`，勾选 `explorer`、`cmd` 等需要的条目 |
| 其他检测到的应用 | 选 `Select which applications...`，只勾需要的程序（如 Keil 的 `UV4`） |

> 第二个菜单来自注册表扫描，Keil 等第三方程序通常只在这里出现。`dialog` 操作：
> 空格勾选、方向键移动、Tab 到 `<Ok>`、Enter 确认。
>
> 输出里的 `[WARNING] ... located outside of default location` 是 Nix 包路径导致的，
> 可忽略。

之后新增 Windows 程序时执行增量扫描：

```bash
winapps-setup --user --add-apps
```

## 日常使用

```bash
winapps help                         # 子命令
winapps UV4                          # 短名 = exe 文件名（不带扩展名）
winapps UV4 ~/Projects/foo.uvprojx   # 用该应用打开文件
winapps windows                      # 整机 Windows 桌面
winapps manual 'C:\path\app.exe'     # 临时启动任意 exe，不创建条目
winapps killrdp                      # 结束所有 FreeRDP 会话
winapps cleanrdp                     # 清理孤立的进程跟踪文件
```

- 应用菜单里也会出现 Windows 程序入口，图标来自 exe。
- `winapps <app>` 会自动启动 VM，不需要先开 virt-manager。
- RDP 会接管 Windows 控制台会话，因此 virt-manager 控制台显示锁屏是正常现象。
- RemoteApp 是单窗口；安装包、许可弹窗、首次配置等多窗口操作建议用
  `winapps windows`。

启动 VM 时，`winapps` 每秒探测 RDP 端口；同一地址连续 2 次可达（首次成功后再等约 1 秒）
才继续，失败或地址变化会重计，整体仍受 `BOOT_TIMEOUT` 限制。该策略由
`winapps-boot.patch` 叠加到上游包，`winapps-launcher` 使用同一实例；升级上游后若补丁
不再适用需同步调整。TCP 可达只表示 3389 已监听，不保证 Windows 已完成登录或桌面就绪。

### 文件互通

| 方式 | 说明 |
| --- | --- |
| 剪贴板 | 文本可用；文件也可复制粘贴（FreeRDP 剪贴板文件通道默认开启） |
| `\\tsclient\home` | 宿主 `~`，来自 `RDP_FLAGS` 的 `+home-drive` |
| `\\tsclient\proj` | 额外共享目录，默认 `~/Projects`；用 `extraDrives` 增删 |
| 拖拽文件 | RDP 不支持，不要依赖 |

### 缩放

`RDP_SCALE` 只接受 `100`、`140`、`180`。默认按 `mySystem.desktop.scale` 自动取最近档位；
需要覆盖时设置 `myHome.gui.winapps.rdpScale` 后重建。

## USB 设备直通

RDP 只重定向剪贴板、音频和磁盘，**不传 USB**。ST-Link、J-Link、CMSIS-DAP、USB-UART
必须通过 libvirt `<hostdev>` 直通给客户机。

### 随 VM 启停自动直通（串口等常接设备）

在 `mySystem.virtualization.usbPassthrough` 里按 `vid:pid` 声明的设备，由
`libvirt-usb-passthrough` 一次性服务写入对应 VM 的持久域配置：

```xml
<hostdev mode='subsystem' type='usb' managed='yes'>
  <source startupPolicy='optional'>
    <vendor id='0x1a86'/>
    <product id='0x55d4'/>
  </source>
</hostdev>
```

之后不需要任何 hook 或手动命令，生命周期完全交给 libvirt：

- **VM 启动**：设备在宿主上就自动解绑内核驱动（`managed='yes'`）并直通给客户机；
  设备没插则按 `startupPolicy='optional'` 丢弃，不会像默认的 mandatory 那样阻塞 VM 启动。
- **VM 关闭 / 崩溃**：QEMU 退出后 libvirt 重新绑定宿主驱动，设备自动归还 Linux。
- 只在下次启动生效：对正在运行的 VM 修改配置不会热插入设备。
- 只改持久 XML，不调用 libvirt 回调；不要用 `qemu.d` hook 里跑 `virsh` 的写法，
  libvirt 官方说明 hook 执行期间守护进程在等它退出，回调会造成死锁。

desktop 已声明 WCH USB Single Serial（`1a86:55d4`，宿主 `/dev/ttyACM0`，配合 `imx`
别名）随 `RDPWindows` 启停移交。它是标准 CDC ACM 设备，Windows 10/11 通常自带
`usbser.sys` 自动枚举出 COM 口；识别不到或需要高波特率时安装 WCH 官方驱动。

```bash
# 应用 Nix 配置后确认持久 hostdev 已写入（服务在 libvirtd 后运行一次）
systemctl status libvirt-usb-passthrough --no-pager
virsh -r -c qemu:///system dumpxml --inactive RDPWindows | grep -A6 '<hostdev'
```

从 `usbPassthrough` 移除条目后服务不会再删除旧 hostdev，需手动清除持久配置（先关机，
或 `--config` 只改下次启动的配置）：

```bash
virsh -c qemu:///system detach-device RDPWindows hostdev.xml --config
```

### 临时直通（手动热插拔）

```bash
winapps-usb                    # 列出「已直通」和「宿主可见且未直通」的设备
winapps-usb attach 0483:3748   # 临时直通，设备 ID 用 vid:pid
winapps-usb detach 0483:3748   # 用完交还 Linux
```

设备 ID 可用 `winapps-usb` 或 `lsusb` 查询。常见示例：ST-Link V2 `0483:3748`、
CH340 `1a86:7523`；J-Link 为 `1366:xxxx`，CMSIS-DAP 为 `0d28:xxxx`。

- **独占**：直通期间 QEMU 用 libusb 占用接口，Linux 的 `/dev/ttyUSB0` 等节点消失，
  `st-flash` / `openocd` / `tio` 无法使用。但 `lsusb` 仍会列出设备，不能据此判断归属；
  `winapps-usb` 的「已直通」列表才准确。
- 同一根探针不能同时给 Linux 和 Windows。频繁切换时，买一根专用探针通常最省事。
- `winapps-usb attach` 只对运行中的 VM 生效；用 `detach` 解绑后，若设备已在
  `usbPassthrough` 列表里，下次启动 VM 仍会自动重新直通。
- virt-manager → Add Hardware → USB Host Device，或 `virsh attach-device --config`
  也能做持久直通，但没有 `usbPassthrough` 自动补的 `startupPolicy='optional'`，设备不在时
  会阻塞 VM 启动。
- GUI 动态重定向：连上 SPICE 控制台后，菜单 Virtual Machine → Redirect USB device。
- ST-Link 在 Windows 首次出现为「未知设备」是正常的，需安装 STSW-LINK009 驱动。
- 串口建议留在 Linux 用 `tio` / `picocom`；若必须给 Windows，同样用
  `winapps-usb attach 1a86:7523`，用完 detach，否则 Linux 侧没有串口节点。

常见错误：

- `winapps-usb` 报「宿主机看不到 ...」或 virsh 报 `Did not find matching USB device`：
  设备不在宿主总线上，或已直通但未 detach。
- `No more available PCI slots`：virt-manager 创建的 `pcie-root-port` 用尽，删除空的
  root port 后重试。

## 客户机上网

工作站角色默认开启 `mySystem.proxy.transparentForVms` 和 `exposeToVms`。透明模式下
客户机不需要配置代理：`virbr0` 上的 TCP 被重定向到宿主 `redsocks`，DNS 被劫持到
mihomo 的 fake-ip DNS；UDP/443（QUIC）被丢弃，迫使浏览器回落到 TCP。

```bash
# 宿主侧检查
systemctl status redsocks --no-pager
ss -tlnp | grep 12345
iptables -w -t nat -S LIBVIRT_PROXY
```

```powershell
# 客户机内：应返回代理出口 IP
curl.exe -s https://api.ipify.org
```

客户机 `nslookup` 看到 `198.18.x.x` 属正常（mihomo fake-ip）。首次切换后可在客户机
执行 `ipconfig /flushdns`。

### 手动代理（备选）

透明规则对私网地址直接 RETURN，因此手动代理可以与透明模式并存；若关闭
`transparentForVms`，则由 `exposeToVms` 在网桥地址上提供转发。宿主不需要开启 Clash 的
「允许局域网连接」，转发只监听 `virbr0`。

```nix
mySystem.proxy.transparentForVms = false;
mySystem.proxy.exposeToVms = true;
```

客户机代理地址是 libvirt 网关 `192.168.122.1`，端口取 `mySystem.proxy.port`（默认
`7897`）。覆盖 WinHTTP 与 WinINET 两套设置：

```powershell
# 管理员 PowerShell：WinHTTP
netsh winhttp set proxy 192.168.122.1:7897 "localhost;127.0.0.1;<local>"
netsh winhttp show proxy
```

WinINET：设置 → 网络和 Internet → 代理 → 手动设置代理，地址 `192.168.122.1`，端口
`7897`，绕过列表填 `localhost;127.0.0.1;<local>`。绕过列表不要写 CIDR，WinINET 不认。

验证：

```bash
ss -tlnp | grep 7897
systemctl status libvirt-proxy-forward --no-pager
curl --noproxy '' -x http://192.168.122.1:7897 -s https://api.ipify.org; echo
```

```powershell
Test-NetConnection 192.168.122.1 -Port 7897
```

## 配置速查

Home Manager（`modules/home-manager/gui/desktop/linux/winapps.nix`）：

| 选项 | 默认 | 说明 |
| --- | --- | --- |
| `myHome.gui.winapps.enable` | `true` | 总开关 |
| `myHome.gui.winapps.vmName` | `"RDPWindows"` | 必须与 `virsh list --all` 一致 |
| `myHome.gui.winapps.windowsUser` | `"mengw"` | Windows 账户名，不是显示名或计算机名 |
| `myHome.gui.winapps.extraDrives` | `proj → ~/Projects` | 额外暴露为 `\\tsclient\<name>` |
| `myHome.gui.winapps.rdpScale` | `null`（自动） | `100` / `140` / `180` |

`~/.config/winapps/winapps.conf` 由 Home Manager 生成，不要手改。需要修改行为时改 Nix
模块（例如 `RDP_FLAGS`、`DEBUG`、`AUTOPAUSE`）。

NixOS：

| 配置 | 说明 |
| --- | --- |
| `mySystem.virtualization.enable` | libvirtd、QEMU/KVM、swtpm、SPICE USB 重定向、`virbr0` 信任 |
| `mySystem.virtualization.usbPassthrough` | `{ vmName; vendorId; productId; }` 列表；随 VM 启停自动直通/归还 USB 设备（默认空，desktop 配了 `1a86:55d4`） |
| `mySystem.proxy.transparentForVms` | 客户机 TCP/DNS 透明代理，需同时开启代理与虚拟化 |
| `mySystem.proxy.exposeToVms` | 在网桥地址转发宿主代理，供客户机手动配置 |
| `windows-vm-media` | 装机盘。desktop 系统闭包常驻，其他主机用 flake 包按需构建 |

## 故障速查

### `winapps-setup` 退出码

| 码 | 含义 |
| --- | --- |
| 1 | 无法进入源码目录 |
| 3 | 已有冲突的 WinApps 安装 |
| 4 | 缺少 `winapps.conf` |
| 7 | 用户不在 `libvirtd` / `kvm` 组 |
| 8 / 9 / 10 | VM 未启动 / 已暂停 / 不存在 |
| 12 | 客户机没有 IP |
| 13 | 3389 不可达 |
| 14 | FreeRDP 认证或协议失败 |
| 15 | 查询已安装程序失败 |
| 16 / 17 | `WAFLAVOR` / `RDP_SCALE` 非法 |

参数错误、依赖缺失、权限不足或 Docker 后端相关错误分别为 2 / 5 / 6 / 11；本仓库使用
libvirt 后端，通常不会遇到 11。

### 3389 不通

```bash
virsh -c qemu:///system domifaddr RDPWindows
IP=$(virsh -c qemu:///system domifaddr RDPWindows | awk '$3 == "ipv4" {print $4; exit}' | cut -d/ -f1)
timeout 5 bash -c "echo > /dev/tcp/$IP/3389" && echo OPEN || echo CLOSED
```

| 现象 | 处理 |
| --- | --- |
| 连接超时 | 防火墙 DROP：在 Windows 里以管理员重跑 `WINAPPS-SETUP.bat`，确认 3389 规则已启用 |
| 立刻拒绝 | 没有监听：重启 Windows；确认 `fDenyTSConnections = 0`；`winver` 确认不是 Home 版 |
| 监听正常但仍连不上 | 检查 Windows 防火墙是否还有更高优先级的阻止规则；脚本已创建 `-Profile Any` 规则 |

### RDP 认证失败

日志在 `~/.local/share/winapps/FreeRDP_Test_*.log`。先在宿主机独立验证凭据：

```bash
IP=$(virsh -c qemu:///system domifaddr RDPWindows | awk '$3 == "ipv4" {print $4; exit}' | cut -d/ -f1)
FREERDP_ASKPASS=~/.local/bin/winapps-askpass xfreerdp +auth-only /v:"$IP" /u:mengw /d: /cert:tofu
```

| 现象 | 处理 |
| --- | --- |
| `ERRCONNECT_LOGON_FAILURE` | 用户名或密码错误。Windows 里用 `whoami` 确认用户名；密码必须是账户密码，不是 PIN |
| 证书名称不匹配 / host key changed | 不要当作正常提示直接放行。先在 virt-manager 控制台或 `virsh dumpxml` 独立确认客户机身份（重建、克隆或 IP 复用都会换证书），确认无误后再用 `/cert:tofu`；不要清空 `~/.config/freerdp/server` 全局信任目录 |
| Kerberos `default realm` 报错 | 干扰信息，FreeRDP 会回退 NTLM |

### 应用启动异常

```bash
winapps cleanrdp
winapps killrdp
sed -n '1,80p' ~/.local/share/winapps/winapps.log
```

`winapps-setup` 生成的短名是 exe 文件名（不带 `.exe`）。找不到条目时先运行
`winapps-setup --user --add-apps`。

### Windows 无法启动（virtio 磁盘）

把已装好的 Windows 从 SATA 切到 virtio 前，先在客户机确认：

```powershell
sc qc viostor
# 期望 START_TYPE : 0 BOOT_START

reg query HKLM\SYSTEM\CurrentControlSet\Services\viostor\StartOverride
# 期望键不存在
```

若出现 `INACCESSIBLE_BOOT_DEVICE`（引导时蓝屏，或提示选择键盘布局），进入 WinRE
（疑难解答 → 高级选项 → 命令提示符），按实际盘符调整 `E:` / `C:`：

```text
drvload E:\viostor\w11\amd64\viostor.inf
reg load HKLM\W C:\Windows\System32\config\SYSTEM
reg delete HKLM\W\ControlSet001\Services\viostor\StartOverride /f
reg unload HKLM\W
wpeutil reboot
```

原因是 PnP 安装可能把 `StartOverride` 写成 `3` 并覆盖 `Start=0`，导致引导阶段不加载
viostor。修复后确认 `Get-Disk` 显示 `Red Hat VirtIO`，`Get-NetAdapter` 显示
`Red Hat VirtIO Ethernet Adapter`。

### 客户机无网络

| 现象 | 处理 |
| --- | --- |
| `redsocks` 未运行，日志提示网桥无地址 | `virsh -c qemu:///system net-list` 确认 `default` 为 active + autostart；服务会自动重试 |
| `ss` 没有 `12345` | 透明代理未启用：确认 `transparentForVms`、`proxy.enable`、`virtualization.enable` 同时开启 |
| `LIBVIRT_PROXY` 规则缺失 | `systemctl restart firewall`，确认防火墙已启用 |
| 客户机 DNS 全部失败 | 宿主 Clash 未运行或 mihomo DNS 的 `1053` 未监听 |
| 只有某个程序不通 | 该程序走 UDP/QUIC 或自带 DoH；UDP/443 已被丢弃，纯 UDP 不在覆盖范围 |
| 手动代理配置后不通 | 确认客户机代理指向 `192.168.122.1:7897`；私网地址不会被透明规则劫持 |

## 维护

### 升级与重建装机盘

desktop 的系统闭包常驻装机盘，刷新输入后重建 `#desktop` 即可。laptop 等主机不运行
desktop 的切换，按「装机盘：desktop 常驻，其他主机按需」构建新介质并改挂，再切换
该系统。

```bash
# desktop 示例
nix flake update winapps
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop
```

`windows-vm-media` 按 `flake.lock` 的 winapps rev 固定抓取上游 `oem/` 脚本。升级输入后
若上游内容变化，构建会因哈希失配而失败；按报错更新
`pkgs/windows-vm-media/default.nix` 里的 `oemFiles` 哈希即可。修改
`WINAPPS-SETUP.bat` 或 `winapps-fix-rdp.ps1` 后也需要重新构建装机盘。

desktop 保留该包是为了让现有 VM 的 CDROM 路径持续可用。确认没有任何 VM 再挂它后，
可从 `hosts/desktop/default.nix` 的 `environment.systemPackages` 移除，节省约 840 MB。
其他主机的按需安装步骤见「装机盘：desktop 常驻，其他主机按需」。

### 卸载

```bash
winapps-setup --user --uninstall   # 删除脚本与桌面条目，保留 VM 和配置目录
```

> 该入口不会删除 VM、Windows 磁盘数据或 `~/.config/winapps`。是否彻底移除由用户
> 另行确认，操作前先备份仍需保留的数据。
