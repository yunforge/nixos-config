# 系统管理

## 部署新配置

```bash
# desktop 主机（Niri / KDE Plasma，默认 Plasma）
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop

# laptop 主机（KDE Plasma 桌面）
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#laptop

# server 主机（无桌面，首次部署前需在目标机器生成 hardware-configuration.nix，见 docs/architecture.md）
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#server

# WSL
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#wsl

# macOS
darwin-rebuild switch --flake ~/Projects/nixos-config#macbook
```

启用 systemd-boot 的 NixOS 主机可从启动菜单选择旧代际。系统代际启动项默认最多保留 10 个（见 `boot.loader.systemd-boot.configurationLimit`）。

> Fish 别名：`updatedp` / `updatedplog` / `updatelp` / `updatelplog` / `updatewsl`

> Noctalia 的 GUI 设置保存在运行时 state（`~/.local/state/noctalia/settings.toml`），
> 可能遮蔽 `programs.noctalia.settings` 的默认值；这些交互状态不由仓库保证。

## 并行构建参数

desktop 设置 `nix.settings.max-jobs = 4` 与 `cores = 5`。其余 NixOS 主机由
`modules/nixos/core` 的 `lib.mkDefault` 保持仓库原值 `"auto"` / `0`，主机可用
普通赋值覆盖。

调优时在 i5-13600KF 上用同一份 zstd 1.5.7 静态库源码并行构建四个独立派生，
按 50 ms 间隔采样，各测两次。20/0 与 4/5 的耗时均值分别为 12.60s 和 11.49s，
nix-daemon cgroup 匿名内存峰值增量均值分别为 2141MiB 和 1267MiB。单个派生耗时从
7.40s 增至 8.10s。数据只反映该构建任务，不是整机跑分。

## 排错

```bash
# 构建时输出详细日志
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop --show-trace --print-build-logs --verbose
```

## 更新 flake 锁定文件

```bash
nix flake update          # 更新所有输入
nix flake update nixpkgs  # 只更新单个输入
```

> `pkgs/` 中独立钉版本的包不会随 `nix flake update` 更新，升级清单与步骤见
> `docs/packages.md`；`windows-vm-media` 等跟随 flake 输入的包则由输入更新带动。
> 说「更新系统」时两件事都要做。

## 查看与清理历史数据

```bash
# 查询当前可用所有历史版本
nix profile history --profile /nix/var/nix/profiles/system

# 清理 7 天之前的所有历史版本
sudo nix profile wipe-history --older-than 7d --profile /nix/var/nix/profiles/system

# 删除旧代际与未使用的包
sudo nix-collect-garbage --delete-old

# 存储优化
nix store optimise
```

> NixOS 主机每周自动 GC（`--delete-older-than 7d`）。周日 12:00 按本地 `flake.lock`
> 重建并切换系统，输入更新和锁文件提交由维护者手动执行。内核更新后需手动重启。
> 定时重建先固定本机仓库当前 HEAD 提交，手动更新输入与提交锁文件的行为不变。
> 工作树有未提交改动或未跟踪且未忽略的文件时记日志跳过本次，Git 命令失败则服务失败，
> 检查后工作树再变化不影响本次构建。
> macOS 不启用这套 NixOS 定时重建/GC 策略。

## 其他常用命令

```bash
# 格式化所有 Nix 文件（nixfmt，RFC 166 风格；裸调用即递归格式化全树）
nix fmt

# 只格式化指定文件
nix fmt path/to/file.nix

# 进入开发环境（git + nixfmt-tree / nixfmt）
nix develop
```
