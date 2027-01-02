# 自维护包

`pkgs/` 下是仓库自行打包的应用与主题：nixpkgs 未收录，或版本、打包方式不满足需求。
它们的版本钉在仓库内，`nix flake update` 不会带动，需要按本清单手工升级。

单一注入点是 `overlays/default.nix`。NixOS 与 macOS 通过 `modules/shared/nix.nix`
的 `nixpkgs.overlays` 消费，flake 输出则暴露 `overlays.default` 与 `packages.*`
（见 `flake.nix`）。Home Manager 使用 `useGlobalPkgs = true`，不单独注入 overlay。
**加包、改包先改 overlay，不要在模块里另起一套。**

## 共用打包库

`pkgs/lib/default.nix` 提供：

- `libSets`：图形库依赖清单；`libSets.winit` 给 `disktree`、`transel`，
  `libSets.gpui` 给 `geetree`、`tty7`；
- `mkDebPayload`：`brave`、`godwit` 的 deb 解包；
- `mkMygoBinary`：`dalibre`、`pulse` 的 MyGo 预编译包；
- `linuxReleaseSources`：把 `amd64` / `arm64` 映射到 `x86_64-linux` / `aarch64-linux`。

各包的运行时库、图标、桌面项等差异仍写在包定义里。

## 清单与消费方

版本以 `pkgs/` 内的定义为准；下表只记录钉法与消费位置。

| 属性名 | 上游 | 钉法 | 当前钉住 | 消费方 |
|--------|------|------|----------|--------|
| `magpie` / `magpie-cli` | [yetone/magpie](https://github.com/yetone/magpie) | tag | `0.1.7923` | `modules/home-manager/gui/apps/linux/utilities.nix`；`magpie-cli` 在 `hosts/wsl/default.nix` |
| `mcpp-m` | [mcpp-community/mcpp](https://github.com/mcpp-community/mcpp) | release 资产（openkal-bundle tar.gz） | `2026.12.27.3` | `modules/home-manager/dev/languages/cpp.nix` |
| `flclash` | [concord-net/FlClash](https://github.com/concord-net/FlClash) | release 资产（deb） | `0.9.7` | `modules/home-manager/gui/apps/linux/media.nix` |
| `dalibre` | [djyde/dalibre](https://github.com/djyde/dalibre) | release 资产（tar.gz） | `0.8.0` | `modules/home-manager/gui/apps/linux/productivity.nix` |
| `pulse` | [egoist/pulse-feedback](https://github.com/egoist/pulse-feedback) | release 资产（tar.gz） | `0.1.31` | `modules/home-manager/gui/apps/linux/utilities.nix` |
| `misterdownloadmanager` | [anefzaoui/misterdownloadmanager](https://github.com/anefzaoui/misterdownloadmanager) | release 资产（deb） | `0.6.1` | `modules/home-manager/gui/apps/linux/utilities.nix` |
| `whitesur-kde` | [vinceliuice/WhiteSur-kde](https://github.com/vinceliuice/WhiteSur-kde) | commit | `cf4df59`（`unstable-2026-08-07`） | `modules/home-manager/gui/desktop/linux/kde-appearance.nix` |
| `whitesur-plasma-splash` | 同上（`plasma/look-and-feel/`） | 跟随 `whitesur-kde` | 同上 | `modules/nixos/desktop/sddm.nix`（仅 Plasma 主机） |
| `whitesur-sddm-theme` | 同上（`sddm/WhiteSur-6.2`） | 跟随 `whitesur-kde` | 同上 | `modules/nixos/desktop/sddm.nix` |
| `pingfang-sc` | [yunforge/Font-PingFang](https://github.com/yunforge/Font-PingFang) | commit（静态镜像） | `497d8df`（`unstable-2019-10-07`） | `modules/nixos/core/locale.nix`；微信 fontconfig 见 `modules/home-manager/gui/apps/linux/communication.nix` |
| `brave` | [brave/brave-browser](https://github.com/brave/brave-browser) | apt deb | `1.101.68` | `modules/home-manager/gui/apps/linux/browsers.nix` |
| `folo` | [yunforge/Folo](https://github.com/yunforge/Folo)（上游 RSSNext/Folo 的 fork） | 源码（fork 分支 commit + pnpm 离线依赖） | `1.18.0`（`94cf0f11`，`feat/local-magpie`） | `modules/home-manager/gui/apps/linux/productivity.nix` |
| `geetree` | [cmzy/geetree](https://github.com/cmzy/geetree) | release 资产（deb） | `0.12.0` | `modules/home-manager/gui/apps/linux/development.nix` |
| `giligili` | [mengdehong/GiliGili](https://github.com/mengdehong/GiliGili) | release 资产（AppImage，GitHub API digest） | `0.1.25` | `modules/home-manager/gui/apps/linux/media.nix` |
| `bennu` | [nsjsv/Bennu](https://github.com/nsjsv/Bennu) | release 资产（deb） | `0.6.2` | `modules/nixos/desktop/default.nix` |
| `godwit` | [godwit-email/godwit](https://github.com/godwit-email/godwit) | 官网 deb | `1.49.0` | `modules/home-manager/gui/apps/linux/communication.nix` |
| `winc` | [DEEIX-AI/Winc](https://github.com/DEEIX-AI/Winc) | 官网 deb | `0.4.0` | `modules/home-manager/gui/apps/linux/development.nix` |
| `rscode` | [rokartur/rscode](https://github.com/rokartur/rscode) | release 资产（tar.gz，x64 / arm64） | `1.151.0.6` | `modules/home-manager/gui/apps/linux/development.nix` |
| `tty7` | [l0ng-ai/tty7](https://github.com/l0ng-ai/tty7) | release 资产（nightly） | `26.10.1-nightly.202612242221` | `modules/home-manager/gui/apps/linux/utilities.nix` |
| `transel` | [pannanxu/transel](https://github.com/pannanxu/transel) | commit 源码 + `cargoHash` | `0.3.1`（`f7d901b`） | `modules/home-manager/gui/apps/linux/utilities.nix`；Niri 动作见 `modules/home-manager/gui/desktop/linux/niri/default.nix` |
| `disktree` | [tobi/disktree](https://github.com/tobi/disktree) | tag 源码 | `1.5.0` | `modules/home-manager/gui/apps/linux/utilities.nix` |
| `libappindicator-gtk2` | [AyatanaIndicators/libayatana-appindicator](https://github.com/AyatanaIndicators/libayatana-appindicator) | 复用 nixpkgs 源码与哈希，GTK2 变体（版本随 nixpkgs，无独立钉版） | 同 nixpkgs `libayatana-appindicator` | `pkgs/xunlei-uos/default.nix`（FHS targetPkgs） |
| `xunlei-uos` | [迅雷 UOS](https://www.xunlei.com)（nixpkgs 同名包同源） | kylinos deb + main.js 托盘菜单补丁 | `1.0.0.5` | `modules/home-manager/gui/apps/linux/utilities.nix` |
| `windows-vm-media` | nixpkgs `virtio-win` + WinApps `oem/` | 跟随 flake 输入 | — | `hosts/desktop/default.nix`（desktop 系统闭包），其他主机按需构建并保留独立 GC root（见 [winapps.md](winapps.md)） |

### Overlay 内的其它本地变体

以下属性由 `overlays/default.nix` 覆盖或组合，没有独立的 `pkgs/<名字>/` 包，
版本跟随 nixpkgs，不参与自维护包版本清单：

| 属性名 | 来源 | 用途 |
|--------|------|------|
| `bibata-cursors` | 覆盖 nixpkgs | 补 36px 光标档位，供 KDE 1.5× 缩放使用 |
| `fcitx5` | 覆盖 nixpkgs | 候选窗面板尺寸对齐补丁；根因见 `docs/quirks.md` |
| `moonlight-qt-video-input` | 覆盖 `moonlight-qt` | 只在视频区域抓键盘，并调整默认串流参数；补丁在 `pkgs/moonlight-qt/` |

### 打包与升级约束

- `magpie` 与 `magpie-cli` 同源、同 `src`、同 `vendorHash`，升版本改一处即可。
- `mcpp-m` 的名字不能改成 `mcpp`（nixpkgs 已有同名但不同的 C 预处理器）；openkal bundle
  的启动脚本按自身位置定位 `lib/<arch>/mcpp.oke` 与 `libexec/okrun`，wrapper 负责把
  `MCPP_HOME` 指到可写目录。
- `flclash` 的 GUI 与 core 必须同目录，`lib/`、`data/` 相对可执行文件解析；
  `$ORIGIN/lib` 由 `autoPatchelfFlags = [ "--preserve-origin" ]` 保留。Nix store 不允许
  setuid，故 TUN 模式不可用。
- `dalibre`、`pulse` 的 GTK 栈靠 `runtimeDependencies` 写 RPATH，必须使用
  `patchelfUnstable`。`pulse` 的 NVIDIA 监控还依赖 `appendRunpaths = "/run/opengl-driver/lib"`。
- `giligili` 用 GPUI，但 AppImage 自带 libmpv、libva、OpenSSL、libxkbcommon 等库，不能改用 `libSets.gpui` 的 nixpkgs 同名库（会被 autoPatchelf 顶替）；wrapper 必须设 `XKB_CONFIG_ROOT` 与 `XLOCALEDIR`，否则自带 libxkbcommon 找不到 XKB / Compose 数据。
- `misterdownloadmanager` 的四个可执行文件必须同在 `$out/bin`：GUI 按
  `current_exe()` 的同级路径查找 Native Messaging Host。
- `rscode` 不是 Electron：主二进制与 `bun`、`bin/`、`resources/app/` 须保持同目录，
  扩展由 `bun` 扩展宿主运行；删除 `product.json` 的 `updateUrl` 关闭应用内更新
  （store 只读）。上游 `nix/release.json` 常滞后一版，以 release 资产名和校验值为准。
- `brave` 的 Chromium 沙箱只认 `/usr/share/fonts`，字体桥接不能拆；Linux 只打
  `x86_64`。`godwit` 也使用 FHS 运行时。
- `folo` 从 fork `yunforge/Folo` 的 `feat/local-magpie` 分支源码构建（Folo 接入本地
  Magpie AI），不再解包上游 deb：pnpm 只装桌面端与两个 layer 工作区，
  `electron-forge package` 用 nixpkgs `electron_44` 现场生成 zip（目录要 `chmod` 可写，
  否则 extract-zip 按 555 建目录后写文件失败）；启动器需导出 `CHROME_DEVEL_SANDBOX`，
  否则脱离 nixpkgs Electron 包装器直接运行会 SIGILL。
- `whitesur-plasma-splash`、`whitesur-sddm-theme` 继承 `whitesur-kde` 的 `version` / `src`，
  只升级 `whitesur-kde`。
- `windows-vm-media` 的 `oem/` 按 `flake.lock` 的 winapps rev 抓取。升级 winapps 后
  哈希失配会显式构建失败，这是同步机制，不是回归。
- `xunlei-uos` 沿用 nixpkgs 的 deb 解包与 FHS 包装，额外把 `libappindicator-gtk2` 加入
  FHS 并写入 `LD_LIBRARY_PATH`（Nix glibc 默认不搜索 FHS `/usr/lib64`），让 Electron 1.8.6
  走 StatusNotifierItem/DBusMenu，由 Plasma 原生渲染托盘菜单；installPhase 仍用
  `substituteInPlace` 把 Linux 托盘菜单改为 `Tray.setContextMenu()` 并在状态变化时重建；
  升级 deb 后若 main.js 片段变化会构建失败，需按新代码更新替换串。
- 升级后至少跑 `nix flake check`；它评估 `packages.*`，能暴露哈希失配和依赖 API 变更。

## 「更新系统」时的固定动作

用户说**「更新系统」**时，除了刷新 flake 输入，还要按本清单升级自维护包：

```bash
# 1. 刷新 flake 输入
nix flake update

# 2. 按下面「按钉法升级」逐个查版本、取哈希并修改包定义

# 3. 格式化与求值检查
nix fmt
nix flake check

# 4. 真实构建或 dry-run 所有 overlay 包
nix build --dry-run \
  .#magpie .#magpie-cli .#mcpp-m .#flclash .#dalibre .#pulse \
  .#misterdownloadmanager .#whitesur-kde .#whitesur-plasma-splash .#whitesur-sddm-theme \
  .#pingfang-sc .#windows-vm-media .#moonlight-qt-video-input .#bibata-cursors .#fcitx5 \
  .#brave .#folo .#geetree .#giligili .#bennu .#godwit .#winc .#rscode .#tty7 .#transel .#disktree \
  .#libappindicator-gtk2 .#xunlei-uos

# 5. 受影响主机的 toplevel
nix build --dry-run .#nixosConfigurations.desktop.config.system.build.toplevel
```

自维护包升级单独提交（`feat(<scope>): 升级到 <版本>`），不要与 flake 输入刷新混在一起，
便于单独回退。

## 按钉法升级

### 通用

- 哈希统一用 SRI。上游发布十六进制 SHA256 时先转换：

  ```bash
  nix hash convert --hash-algo sha256 --to sri <hex>
  ```

- GitHub tag / commit 的源码哈希：

  ```bash
  nix flake prefetch --json github:<owner>/<repo>/<tag 或 rev> | jq -r .hash
  ```

- `vendorHash`、`cargoHash` 只在依赖清单变化时重算：先填 `lib.fakeHash` 跑一次构建，
  取报错里的 `got:`。
- 升级只改版本、rev、哈希和必要的资产名；wrapper、目录布局、运行时依赖不要顺手改。
- 不要用应用内的“检查更新 / 安装更新”：它们把新版本写回只读的 store 目录，必然失败。

### GitHub tag / commit 源码

**`magpie`**

```bash
# 查 tag
git ls-remote --tags --refs https://github.com/yetone/magpie \
  | sed 's#.*refs/tags/##' | sort -V | tail -3

# src 哈希
nix flake prefetch --json github:yetone/magpie/v<版本> | jq -r .hash
```

改 `version` 与 `src.hash`；`go.mod` / `go.sum` 变化时再重算 `vendorHash`。

**`whitesur-kde`**

```bash
nix flake prefetch --json github:vinceliuice/WhiteSur-kde/<rev> | jq -r .hash
git log -1 --format=%ci <rev>   # 取日期填 version
```

只覆盖 nixpkgs 的快照，目标是补上 `plasma/look-and-feel/*/contents/logout`；升级前确认
目标提交仍包含该目录。两个派生包继承它的 `version` / `src`，无需单独改。

**`pingfang-sc`**

静态镜像，不跟版本。换 rev 时：

```bash
nix flake prefetch --json github:yunforge/Font-PingFang/<rev> | jq -r .hash
```

改 `rev`、`hash` 与 `version` 日期，并确认 `SC/PingFangSC_*.otf` 仍是需要的六个字重。

**`disktree`**

```bash
git ls-remote --tags --refs https://github.com/tobi/disktree \
  | sed 's#.*refs/tags/##' | sort -V | tail -3
nix flake prefetch --json github:tobi/disktree/v<版本> | jq -r .hash
# cargoHash：填 lib.fakeHash 后跑
nix build --no-link .#disktree
```

改 `version` / `tag` / `src.hash` / `cargoHash`。

**`transel`**

```bash
git ls-remote --tags --refs https://github.com/pannanxu/transel \
  | sed 's#.*refs/tags/##' | sort -V | tail -3
nix flake prefetch --json github:pannanxu/transel/<rev> | jq -r .hash
```

改 `version`、`rev`、`src.hash`，再按构建报错重算 `cargoHash`，最后真实构建：

```bash
nix build .#transel
```

确认 `wayland-actions.patch` 仍能干净应用。字体跟随系统：`preCheck` 通过
`LD_LIBRARY_PATH` 找到 dlopen 的 fontconfig，`postFixup` 给安装后的程序补 RUNPATH；
升级后可用 `patchelf --print-rpath` 核对。

**`folo`**：从 fork `yunforge/Folo` 的 `feat/local-magpie` 分支源码构建。

```bash
# 取分支当前 commit
git ls-remote https://github.com/yunforge/Folo refs/heads/feat/local-magpie

# src 哈希
nix flake prefetch --json github:yunforge/Folo/<rev> | jq -r .hash
```

改 `rev` 与 `version`（取 `apps/desktop/package.json`）；`pnpm-lock.yaml` 变化时重算
`pnpmDeps.hash`（填 `lib.fakeHash` 跑 `nix build .#folo` 取 got）。fork 分支落后上游时
先同步再构建；Electron 用 nixpkgs `electron_44`，版本差异只在补丁号内即可。

### GitHub Release：带校验文件

升级只改 `version` 和对应平台的哈希。`flclash`、`dalibre` 使用
`(import ../lib).linuxReleaseSources` 的 `amd64` / `arm64` 两个槽位；`mcpp-m` 自
`2026.12.20.1` 起只发单一的 openkal bundle（一份哈希）；`misterdownloadmanager` 目前只有 `x86_64-linux`。

```bash
# 查 release tag
curl -sI https://github.com/<owner>/<repo>/releases/latest | grep -i '^location'

# mcpp-m：单一 openkal bundle 的 .sha256（十六进制）
curl -sL https://github.com/mcpp-community/mcpp/releases/download/v<版本>/mcpp-<版本>-openkal-bundle.tar.gz.sha256
nix hash convert --hash-algo sha256 --to sri <hex>

# flclash：只取 Linux 两个 deb
curl -sL https://github.com/concord-net/FlClash/releases/download/v<版本>/FlClash-<版本>-SHA256SUMS \
  | grep 'linux-\(amd64\|arm64\)\.deb'
nix hash convert --hash-algo sha256 --to sri <hex>

# dalibre：只取 Linux 两个 tar.gz
curl -sL https://github.com/djyde/dalibre/releases/download/v<版本>/SHA256SUMS \
  | grep 'linux-\(amd64\|arm64\)\.tar\.gz'
nix hash convert --hash-algo sha256 --to sri <hex>

# misterdownloadmanager：只有 x86_64 deb
curl -sL https://github.com/anefzaoui/misterdownloadmanager/releases/download/v<版本>/SHA256SUMS.txt \
  | grep 'linux-x86_64\.deb'
nix hash convert --hash-algo sha256 --to sri <hex>
```

资产名分别由包内 URL 模板决定；上游改命名时按 404 报错同步改模板。

### GitHub Release：无校验文件

**`pulse`**：版本读应用更新器使用的那份清单；同样使用 `linuxReleaseSources` 的
两个槽位，哈希直接预取。

```bash
curl -sL https://github.com/egoist/pulse-feedback/releases/latest/download/update-linux-amd64.json \
  | jq -r .version
nix store prefetch-file --json \
  https://github.com/egoist/pulse-feedback/releases/download/v<版本>/pulse-<版本>-linux-amd64.tar.gz \
  | jq -r .hash
# arm64 同理
```

**`tty7`**：nightly 版本和两个资产。

```bash
curl -fsSL https://github.com/l0ng-ai/tty7/releases/download/nightly/nightly.json | jq -r '.version'
nix store prefetch-file --json --hash-type sha256 \
  https://github.com/l0ng-ai/tty7/releases/download/nightly/tty7-<版本>-linux-x86_64.tar.gz \
  | jq -r .hash
nix store prefetch-file --json --hash-type sha256 \
  https://github.com/l0ng-ai/tty7/releases/download/nightly/tty7-server-linux-x86_64-musl \
  | jq -r .hash
```

改 `version`、`appHash`、`serverHash`。stable 通道同理，只把 tag 换成版本 tag。

### GitHub Release：asset digest

`geetree`、`giligili` 从 GitHub API 读取资产 `digest`（`sha256:<hex>`）。API 需要
`User-Agent`：

```bash
curl -sS -H 'User-Agent: nixos-config-maintainer' \
  https://api.github.com/repos/<owner>/<repo>/releases/latest \
  | jq -r '.tag_name, (.assets[] | [.name, .digest] | @tsv)'
# digest 形如 sha256:<hex>，取 <hex> 后转 SRI
nix hash convert --hash-algo sha256 --to sri <hex>
```

- `geetree`：资产 `GeeTree_amd64.deb`，再用上游 `SHA256SUMS` 交叉核对。
- `giligili`：资产 `giligili-linux-x64.AppImage`（Linux x64 只有 AppImage）。
- `rscode`：资产 `RSCode-<版本>-linux-<arch>.tar.gz`（`x64` / `arm64` 槽位）；标题里的
  `linux-x64.json` 等是更新清单，不是安装包。发布版本是四位（如 `1.151.0.4`），
  `product.json` 里的 `version` 是三位（`1.151.0`），别混用。也可靠 release 说明的
  SHA-256 表交叉核对。

### 官网或 apt 仓库

**`godwit`**：GitHub Releases 没有二进制附件。

```bash
curl -sIL https://godwit.email/download/linux-amd64 | grep -i '^location:' | tail -1
nix store prefetch-file --json --hash-type sha256 \
  https://dl.godwit.email/godwit_<版本>_amd64.deb | jq -r .hash
```

改 `version` 与 `hash`。升级后可用 `go version -m opt/godwit/godwit` 确认 deb 内嵌的
mygo 版本。

**`winc`**：官网提供 deb、rpm、AppImage 与 `SHA256SUMS`，本包只取 x86_64 deb。

```bash
curl -fsSL https://winc.si/releases/SHA256SUMS | grep 'linux-x64\.deb'
nix hash convert --hash-algo sha256 --to sri <hex>
```

改 `version` / `hash`，然后 `nix build .#winc`。

**`brave`**：Linux 官方渠道是 apt 仓库，stable 以仓库 `Packages` 为准。

```bash
curl -fsSL https://brave-browser-apt-release.s3.brave.com/dists/stable/main/binary-amd64/Packages \
  | awk '/^Version:/{print $2}' | sort -V | tail -1
curl -fsSL https://brave-browser-apt-release.s3.brave.com/dists/stable/main/binary-amd64/Packages \
  | awk 'BEGIN{RS=""} /^Package: brave-browser$/ && /Version: <版本>/ {print}'   # 取 Filename / SHA256
nix hash convert --hash-algo sha256 --to sri <hex>
```

只改 `version`、`url`、`hash`；字体桥接与 FHS 定义不用动。

### 跟随 flake 输入

**`windows-vm-media`**：`version` 继承 nixpkgs 的 `virtio-win`，`oem/` 脚本按
`flake.lock` 的 winapps rev 抓取。升级 winapps 输入后哈希失配会显式失败，按报错重取：

```bash
nix store prefetch-file --json \
  https://raw.githubusercontent.com/winapps-org/winapps/<新 rev>/oem/<文件名> | jq -r .hash
```

## 新增自维护包

1. 新建 `pkgs/<名字>/default.nix`，文件头写清打包原因、钉法与升级步骤；
2. 在 `overlays/default.nix` 用 `prev.callPackage` 注入，并注明用途与消费方；
3. 在本文件清单表补一行；
4. 运行 `nix flake check`；它按 `meta.platforms` 评估 `packages.<名字>`。
