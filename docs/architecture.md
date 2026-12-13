# 架构速查

仓库地图：模块分层、选项归属、角色组合、主机差异与平台边界。改配置前先看这里；
子系统索引见 [README.md](README.md)，部署入口见 [../README.md](../README.md)。

## 关键路径

- `flake.nix`：唯一入口（inputs、各主机输出、overlays/packages/checks、devShell/formatter）。
- `hosts/<host>/`：只放主机差异；必要时含 `hardware-configuration.nix`。
- `modules/nixos/`（系统层）与 `modules/darwin/`（macOS 系统层）由 `modules/shared/nix.nix` 共享 Nix 设置与 overlay 注入。
- `modules/home-manager/`：用户层（common / dev / gui / platform / profiles）；
  `overlays/` + `pkgs/`：自维护包注入点与包本体；`docs/`：子系统说明。

## 模块分层

原子模块 → 能力模块 → 角色 → 主机：

- 原子模块 `modules/*/<域>/<工具>.nix` 实现单一功能；域 `default.nix` 聚合同类能力并用
  `mkDefault` 给出域内默认开关；角色 profile 决定设备类型；主机只写真实差异。
- `nixos/core`：引导、Nix、用户、SSH、locale、GC、自动升级、nix-ld，所有 NixOS 主机共享。
- `nixos/{hardware,desktop,networking,virtualization}`：能力域。hardware/desktop 的聚合
  默认值随域开关生效，networking 只聚合，virtualization 由
  `mySystem.virtualization.enable` 控制。
- HM `common`：shell / editors / tools / ai，所有主机无条件导入；`dev`：语言工具链；
  `gui`：`apps/shared`（跨平台配置）、`apps/linux`（Linux 应用）、`desktop/linux`
  （Niri / Noctalia / 主题 / WinApps）；`platform/linux.nix` 配置 Linux 的 XDG 用户目录。

## 选项约定

- 选项就近定义；`rg 'mkEnableOption|mkOption' modules/` 是唯一权威，文档不维护清单。
- 系统 `mySystem.*`，用户 `myHome.*`。`mySystem.hardware/desktop/virtualization.enable`
  默认关，角色用 `mkDefault` 打开；域聚合模块再给默认组合，主机只写例外，
  关单项用 `lib.mkForce`。
- `mySystem.primaryUser` 默认 `yunforge`；`mySystem.configDir` 默认
  `$HOME/Projects/nixos-config`。`mySystem.users` 以用户名为键
  （`mySystem.users.<name>`），主用户默认启用并固定 UID / subID。
- HM 开关由 `lib.homeProfile` 接线：`myHome.cli/dev.enable` 默认开，
  `myHome.gui/desktop.enable` 默认关。workstation 角色打开 `gui`，并让 `desktop.enable`
  跟随 `mySystem.desktop.enable`；macbook 打开 `gui` 但只导入 `gui/apps/shared`；
  server / wsl 不打开 `gui/desktop`。`myHome.ai.enable` 由 `common/ai` 定义，与 `cli` 解耦。
- 叶子开关由 `lib/` 工厂生成：`myHome.dev.languages.<name>.enable`、
  `myHome.gui.apps.<name>.enable`，仅在本域开关开启时生效。
- MIME 默认应用不写死；唯一例外是 `inode/directory → bennu.desktop`。

## 角色组合

| 设备 | 系统 / HM 角色 | 组合 |
|------|----------------|------|
| `desktop` | workstation / workstation | core + hardware + desktop（Plasma、Niri）+ virtualization + proxy + tailscale；HM common + dev + gui + desktop |
| `laptop` | workstation / workstation | 同 desktop，仅 Plasma 会话 |
| `server` | server / server | core + SSH 仅密钥；无 desktop/hardware/virtualization，代理默认关；HM common + dev |
| `wsl` | wsl / wsl | core + NixOS-WSL + 代理探测；无桌面/硬件；HM common + dev |
| `macbook` | darwin / macbook | `modules/darwin` + Homebrew cask；HM common + dev + gui/apps/shared |

server 角色关闭密码认证与 root 密码登录，server / wsl 沿用
`services.openssh.openFirewall` 的默认行为放行 22。

desktop 只在有线接口 `eno1` 放行 `config.services.openssh.ports`，laptop 在 `en+` /
`eth+` 上放行同一组端口，普通 Wi-Fi 不放行。`en+` / `eth+` 是 iptables 的接口名前缀
匹配，只表示这些网卡上的入站端口被放行，并不代表该网络可信或经过认证。`tailscale0`
与 `virbr0` 属于 `trustedInterfaces`，按可信接口整体放行。

desktop 的 Magpie 仅监听回环，3425 不再全局放行，需要时在对应主机单独开。切换前先在
目标主机确认能从有线网络登录，不假定 laptop 已经入网。

macbook 不导入 `gui/apps/linux` 与 `gui/desktop/linux`。

## 主机差异

- `desktop`：Steam、i2c/DDC 调光、EDID 冷启动自愈；RTX 3060Ti、4K@150Hz；
  另有 DP-1 合成 EDID 输出供 Sunshine 串流。
- `laptop`：仅 Plasma；内屏 1080p；MX150（legacy PRIME offload）、TLP；libvirt TPM2 修复。
- `server`：无桌面；首次部署见下节。
- `wsl`：`boot.isContainer`；`hosts/wsl/proxy.nix` 探测宿主代理地址。
- `macbook`：nix-darwin + Homebrew casks；用户配置只共享 `common`、`dev` 与
  `gui/apps/shared`。

## 部署前 server 准备

`hosts/server/default.nix` 声明主机名、SSH 授权公钥与引导方式，并用占位根分区让
flake 可求值；真实布局由目标机生成的 `hardware-configuration.nix` 提供。首次部署：

```bash
sudo nixos-generate-config --root /mnt
# 将生成的 hardware-configuration.nix 放到 hosts/server/ 并在 default.nix 导入，
# 同时用生成的真实分区替换占位的 fileSystems."/"
```
占位根分区只服务 CI 与 dry-build；真实布局以生成结果为准。

## 平台共享边界

配置共享、安装方式分开：

- 所有主机共享 `common` 的 Fish / tmux / Neovim / CLI 工具；Linux 专属工具由叶子模块按
  `stdenv.hostPlatform.isLinux` 过滤。
- `dev` 语言工具链在 workstation / server / wsl / macbook 都导入。
- Ghostty / VSCode 的用户配置由 Linux 工作站与 MacBook 共享；Linux 走 HM 装包，
  macOS 走 `modules/darwin/gui.nix` 的 Homebrew cask（HM 侧 `package = null`）。
- Linux GUI 应用、Niri / Noctalia、主题、输入法只属于 Linux 工作站；输入法只在系统层
  `modules/nixos/desktop` 接线。macOS 系统设置与 Homebrew 只属于 `modules/darwin`。

禁止在公共模块写设备名判断，也不为单台设备复制整份配置；新设备优先组合角色。

## Overlay 与 HM 接线

`overlays/default.nix` 是 `pkgs/` 的唯一注入点，消费方为 `modules/shared/nix.nix`
（NixOS core 与 darwin base 共用）以及 `flake.nix` 的 `overlays.default` 与
`packages.*`。`windows-vm-media` 的 `oem/` 按 `flake.lock` 的 winapps rev 抓取，
跟随 flake 输入。

HM 用 `useGlobalPkgs = true` 复用系统 nixpkgs，不重复注入 overlay。`flake.nix` 的
`mkHomeManager` 是 NixOS / darwin 共用接线：用户名默认取 `mySystem.primaryUser`
（darwin 传 `system.primaryUser`），`profile` 指定
`modules/home-manager/profiles/<角色>.nix`。自维护包升级见 [packages.md](packages.md)。
