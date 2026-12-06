# 开发环境

## 全局环境

**全局环境**：由 home-manager 管理的用户环境，**按角色组合**而非按设备复制：

| 层 | 位置 | 内容 |
|----|------|------|
| common | `modules/home-manager/common/` | 所有主机共享：shell / editors / 命令行工具 / AI 工具（`common/ai/`） |
| dev | `modules/home-manager/dev/languages/` | 语言工具链（Go / Node / Rust / Python / C++ / 其它 LSP） |
| gui/apps/shared | `modules/home-manager/gui/apps/shared/` | 跨平台 GUI 应用配置（Ghostty / VSCode） |
| platform | `modules/home-manager/platform/` | 平台专属用户级适配（Linux 的 XDG 用户目录） |

各设备的用户环境由角色 profile 组合（`modules/home-manager/profiles/`）：

| 设备 | common | dev | gui apps | 桌面会话 |
|------|--------|-----|----------|----------|
| desktop / laptop | ✓ | ✓ | shared + linux | ✓（Niri / Noctalia / 主题 …） |
| server | ✓ | ✓ | ✗ | ✗ |
| wsl | ✓ | ✓ | ✗ | ✗（无 Linux 桌面会话） |
| macbook | ✓ | ✓ | shared（macOS 用 Homebrew 安装） | ✗（macOS 自己的桌面） |

common 与 dev 里的 Linux 专属工具由各叶子模块用 `lib.optionals stdenv.hostPlatform.isLinux`
自行过滤，公共模块里**没有设备名称判断**。

- Shell：Fish + 常用 CLI 工具（eza / zoxide / bat / fzf / ripgrep / fd / jq / yq）
- 编辑器：Neovim（`nvim`）+ VSCode（GUI）+ CLion
- AI 编程：Claude Code（`cc` 别名）、pi-coding-agent、CodeX、herdr（统一在 `modules/home-manager/common/ai/`，受 `myHome.ai.enable` 门控）
- GitHub CLI：`gh`（`~/.config/gh/config.yml` 由 `programs.gh.settings` 生成，`gh config set` 的改动会被下次激活覆盖；`hosts.yml` 与登录状态不接管，token 在 keyring）

### 语言工具链

| 语言 | 工具 | LSP / 辅助 |
| --- | --- | --- |
| Go | `go` | gopls |
| Node.js | `volta`（`node`/`npm` 通过 `volta install` 安装）、`pnpm` | biome、vtsls、astro-language-server、svelte-language-server、angular-language-server、eslint |
| Rust | `rustc`、`cargo` | rust-analyzer、rustfmt、clippy、cargo-watch/audit/outdated/nextest、taplo、cargo-cross |
| Python | `python3`（**跟随 nixpkgs 默认，不钉版本**，升级 flake 时整体平移）、`uv` | ruff、pyright、pre-commit、pytest（cov / asyncio）、ipdb、huggingface-hub |
| C/C++ | `gcc`、`cmake`、`ninja`、`mcpp-m` | clangd / clang-format / clang-tidy（clang-tools）、cppcheck、gdb、lldb、bear；Linux 另装 valgrind、perf、flamegraph、hotspot、strace、ltrace |
| 其他 | bash / lua / nix / markdown / yaml / kdl | bash-language-server、lua-language-server、nil、marksman、ltex-ls-plus、yaml-language-server、kdlfmt |

> 注意：Python 使用 `uv` 作为首选包管理器（替代 pip/poetry）。

> 注意：Node.js 运行时不在 Nix 里，rebuild 后需先 `volta install node@<版本>`；
> 下载源由 `~/.volta/hooks.json`（`node.nix` 生成）指向中科大镜像。`pnpm` 等 Nix
> 包自带 Node 运行时，不受影响。Volta 只在 `package.json` 声明 `volta` 字段时切换
> 版本，不读 `.nvmrc` / `.node-version`。

### 包源镜像

| 工具 | 配置位置 | 镜像 |
| --- | --- | --- |
| nix | `modules/shared/nix.nix` 的 `substituters` | 中科大优先 |
| pip（仅 venv / pre-commit 内嵌） | `~/.config/pip/pip.conf` | 中科大 PyPI |
| uv | `~/.config/uv/uv.toml` | 中科大 PyPI（uv 不读 pip.conf） |
| huggingface | `home.sessionVariables.HF_ENDPOINT`（`python.nix`） | hf-mirror.com（禁用 Xet） |
| npm / pnpm | `~/.npmrc` | npmmirror |
| Node 发行版（volta） | `~/.volta/hooks.json`（`node.nix`） | 中科大 node 镜像 |
| cargo | `~/.cargo/config.toml` | 中科大 sparse 索引 |
| go | `home.sessionVariables.GOPROXY`（`go.nix`） | goproxy.cn（阿里云 goproxy 兜底） |
| podman / docker | `virtualisation.containers.registries.settings` | 华为云 SWR 路径镜像（docker.io） |

这些域名都在 `modules/nixos/networking/proxy.nix` 的 `no_proxy` 白名单里，
代理规则变化时也不会绕回海外线路。例外是 `hf-mirror.com`：实测经代理约 9.5 MB/s、
直连约 6.8 MB/s（10–50 MB 分片），故不加入白名单、留在代理路径上。Docker Hub 走华为 `ddn-k8s` 路径镜像，
Podman 会自动重写镜像地址，镜像不可用时回退 Docker Hub；代理保留给 GitHub
Releases 等没有国内镜像的源。

pip/npm/cargo/uv 的配置文件由 Home Manager 生成，手工修改会在下次激活时被覆盖；
项目需要别的源时，在项目里放 `.npmrc` / `.cargo/config.toml` / `pip.conf` /
`uv.toml` 做项目级覆盖。huggingface 的 `HF_ENDPOINT` / `HF_HUB_DISABLE_XET`
由 HM 环境变量注入（不是配置文件），项目可用同名环境变量临时覆盖；Xet 关闭
是因为 hf-mirror 不代理 Xet 存储。Volta 的 Node 下载源由 `~/.volta/hooks.json`
（`node.nix` 生成）重定向到中科大镜像，不读 `.npmrc`。

## 项目环境

**项目环境**：每个项目通过 `flake.nix` 定义开发定制环境。

项目环境的优先级是最高的，其中的依赖会覆盖全局环境中的同名依赖。

### nix shell

```bash
$ hello
fish: 未知的命令：hello

# 1. 进入一个包含 hello 的临时环境
$ nix shell nixpkgs#hello
$ hello
世界你好！

# 2. 退出环境
$ exit

# 3. 直接运行 cowsay，用完即走
nix run nixpkgs#cowsay -- "Hello, Nix!"
```

- `nix shell`：用于进入到一个含有指定 Nix 包的环境并为它打开一个交互式 shell。
- `nix run`：用于直接运行一个 Nix 包，而不需要进入环境。

## 容器的开发环境（Distrobox）

desktop / laptop 已启用 Distrobox + Podman，可快速进入其它发行版环境：

```bash
arch     # distrobox enter arch
ubuntu   # distrobox enter ubuntu
```

### 容器 home 与宿主隔离

distrobox 默认拿宿主 `$HOME` 当容器 home，两个方向都会出问题：

- 宿主 HM 生成的 `~/.config/fish` 被容器里的 fish 读到，里面引用了容器没装的
  `eza` / `zoxide`，进容器就报错；
- 容器里 `pip install --user` / `cargo install` 写进 `~/.local/bin`、`~/.cargo/bin`，
  宿主 PATH 里又有这些目录，容器装的二进制“跑”到了宿主上，绕过 NixOS 包管理。

`myHome.cli.tools.distrobox`（`modules/home-manager/common/tools/distrobox.nix`）默认跟随
系统层的 Distrobox 开关，并写
`~/.config/distrobox/distrobox.conf`，设 `container_home_prefix = ~/.distrobox`：
新容器的 `HOME` 与 `XDG_*` 全部落在 `~/.distrobox/<name>`，宿主的 fish 配置和宿主
PATH 都不再被卷入。容器里 `distrobox` 可能有自己的 fish（arch/ubuntu 里装了），
读的是容器 home 里 `/etc/skel` 复制出来的默认配置。

该键只在 `distrobox create` 时写进容器配置，改完必须重建容器（容器里手动装的包会丢，
先记下来）：

```bash
podman exec arch pacman -Qqe                 # 记下 arch 里手动装的包
podman exec ubuntu bash -lc 'apt-mark showmanual'
distrobox rm --force arch ubuntu
distrobox create --name arch --image docker.io/library/archlinux:latest
distrobox create --name ubuntu --image docker.io/library/ubuntu:latest
distrobox-export --app <app>                 # 之前导出到宿主菜单的重新导出
```

注意隔离的是“默认写入位置”，不是权限边界：宿主 `$HOME` 仍以同一 UID 挂载在容器里
（`/home/yunforge`，进程可用 `$DISTROBOX_HOST_HOME` 拿到），`~/Projects` 照旧能访问。
真要互不干扰，就别在容器里用 `--user` / `-g` 装东西。
