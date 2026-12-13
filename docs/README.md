# 文档索引

按改动主题查表。仓库总规则见 [../AGENTS.md](../AGENTS.md)，部署入口见
[../README.md](../README.md)。

| 改动主题 | 文档 | 对应代码 |
|------|------|----------|
| 仓库结构、模块分层、选项约定、角色组合、主机差异 | [architecture.md](architecture.md) | `flake.nix`、`lib/`、`modules/`、`hosts/` |
| 平台坑位 / workaround / 待上游修复 | [quirks.md](quirks.md) | 相关模块注释 |
| Fish、环境变量、PATH | [fish.md](fish.md) | `modules/home-manager/common/shell/` |
| Ghostty 终端 | [ghostty.md](ghostty.md) | `modules/home-manager/gui/apps/shared/ghostty.nix` |
| 输入法（水杉、候选窗） | [input.md](input.md)、[themes.md](themes.md) | `modules/nixos/desktop/`、`modules/nixos/core/` |
| 桌面主题 / GTK / Qt / 图标 / KDE 外观 | [themes.md](themes.md)、[quirks.md](quirks.md) | `modules/home-manager/gui/desktop/linux/themes/`、`modules/home-manager/gui/desktop/linux/kde-appearance.nix` |
| Niri 快捷键、窗口与布局规则 | [niri.md](niri.md) | `modules/home-manager/gui/desktop/linux/niri/` |
| Omarchy 虚拟机一键启动、聚焦与窗口行为 | [niri.md](niri.md) | `modules/home-manager/gui/desktop/linux/omarchy.nix` |
| 装了哪些应用 | [softwares.md](softwares.md) | `modules/home-manager/gui/apps/` |
| 自维护包、升级与「更新系统」 | [packages.md](packages.md) | `pkgs/`、`overlays/default.nix` |
| 开发工具链、Distrobox | [environment.md](environment.md) | `modules/home-manager/dev/`、`modules/home-manager/common/tools/` |
| AI Agent 用户环境 | [ai.md](ai.md) | `modules/home-manager/common/ai/` |
| tmux 会话持久化 | [tmux.md](tmux.md) | `modules/home-manager/common/tools/tmux.nix`、`tests/tmux-persistence.sh` |
| WinApps / Windows 虚拟机 | [winapps.md](winapps.md) | `modules/home-manager/gui/desktop/linux/winapps.nix`、`modules/nixos/virtualization/` |
| Sunshine / Moonlight 串流 | [sunshine.md](sunshine.md) | `hosts/desktop/sunshine.nix`、`hosts/desktop/sunshine-edid.py` |
| 部署、升级、垃圾回收 | [manager.md](manager.md) | — |
