# nixos-config

个人 NixOS / nix-darwin 配置，由 Nix Flakes + Home Manager 声明式管理。
模块分层、角色组合与主机差异见 [docs/architecture.md](docs/architecture.md)，
子系统文档入口见 [docs/README.md](docs/README.md)。

## 主机

| 主机 | 系统 | 说明 |
|------|------|------|
| `desktop` | x86_64-linux | 工作站：Niri + KDE Plasma（默认 Plasma），RTX 3060Ti、4K@150Hz |
| `laptop` | x86_64-linux | 工作站：KDE Plasma，内屏 1080p，MX150 PRIME offload |
| `server` | x86_64-linux | 无桌面；SSH 仅密钥认证 |
| `wsl` | x86_64-linux | WSL2，CLI-only |
| `macbook` | aarch64-darwin | nix-darwin + Homebrew cask |

## 验证与部署

先验证，再部署。以 `desktop` 为例：

```bash
nix fmt
nix flake check
nix build --dry-run .#nixosConfigurations.desktop.config.system.build.toplevel
sudo nixos-rebuild switch --flake ~/Projects/nixos-config#desktop
```

其他主机（`laptop` / `server` / `wsl` / `macbook`）的部署命令、Fish 别名与排错见
[docs/manager.md](docs/manager.md)。`server` 首次部署前先按
[部署前 server 准备](docs/architecture.md#部署前-server-准备)生成并导入硬件配置。

启用 systemd-boot 的 NixOS 主机可从启动菜单回滚到旧代际（默认保留 10 个）。

「更新系统」= `nix flake update` + 升级 `pkgs/` 自维护包，步骤见
[docs/packages.md](docs/packages.md)；GC、定时重建等维护操作见
[docs/manager.md](docs/manager.md)。

## 文档

按修改主题查 [docs/README.md](docs/README.md)。常用入口：
[架构与角色组合](docs/architecture.md)、[平台坑位](docs/quirks.md)、
[部署、升级与 GC](docs/manager.md)、[自维护包](docs/packages.md)。
