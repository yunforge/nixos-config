# folo —— AI RSS 阅读器（上游 RSSNext/Folo 的 fork：yunforge/Folo）
#
# 为什么自己打包：桌面端要跑 fork 的 feat/local-magpie 分支（Folo 接入本地
# Magpie AI），上游 release deb 不含这些改动，所以从源码构建。
#
# 构建流程对应上游 .github/workflows/build-desktop.yml：
#   1. pnpm 过滤安装桌面端与两个 layer 工作区（跳过 mobile / web 的依赖）；
#   2. build:packages（readability）→ update:main-hash → electron-vite build；
#   3. electron-forge package 打 asar。Electron 用 nixpkgs 的 electron_44：
#      zip 由 store 里的 electron 目录现场生成，绕过下载，也避开 store 只读权限
#      （extract-zip 会按 555 建目录导致后续写文件失败）。
#
# 沙箱：nixpkgs electron 已 patchelf 好 RPATH，不再需要 deb 时代的 FHS 运行时。
#
# 升级步骤：
#   1. 改 rev 与 version（apps/desktop/package.json），重取 src hash：
#      nix flake prefetch --json github:yunforge/Folo/<rev> | jq -r .hash
#   2. lockfile 变化时重算 pnpmDeps hash：填 lib.fakeHash 跑构建取 got 值；
#   3. 工作区包名变化时同步 pnpmWorkspaces。
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpm_12,
  pnpmConfigHook,
  nodejs_22,
  electron_44,
  zip,
  writableTmpDirAsHomeHook,
}:
let
  pnpm = pnpm_12;
  version = "1.18.0";
  rev = "94cf0f1143339c035afc30b42b5f9c1af0dc94cd";

  src = fetchFromGitHub {
    owner = "yunforge";
    repo = "Folo";
    inherit rev;
    hash = "sha256-emd41HaPW+hMuO9iahRc4H8/bqAK03kUAQqhMj/ejMo=";
  };

  # 桌面端本身、主进程与渲染层两个 layer 工作区及其依赖。
  pnpmWorkspaces = [
    "Folo..."
    "@follow/electron-main..."
    "@follow/web..."
  ];
in
stdenv.mkDerivation {
  pname = "folo";
  inherit version src;

  pnpmDeps = fetchPnpmDeps {
    inherit
      pnpm
      version
      src
      pnpmWorkspaces
      ;
    pname = "folo";
    fetcherVersion = 5;
    hash = "sha256-XB5r4lmQkVFQSENWBFIUtpB8tAGWAmhX5S8mvrk9LRw=";
  };

  inherit pnpmWorkspaces;

  nativeBuildInputs = [
    nodejs_22
    pnpm
    pnpmConfigHook
    writableTmpDirAsHomeHook
    zip
  ];

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
    VITE_WEB_URL = "https://app.folo.is";
    VITE_API_URL = "https://api.follow.is";
    NODE_OPTIONS = "--max-old-space-size=8192";
    TURBO_TELEMETRY_DISABLED = "1";
    pnpm_config_pm_on_fail = "ignore";
  };

  postPatch = ''
    # 让 forge 从本地 zip 取 Electron，不访问网络。
    substituteInPlace apps/desktop/forge.config.cts \
      --replace-fail '  packagerConfig: {' \
        '  packagerConfig: {
    electronZipDir: process.env.FOLO_ELECTRON_ZIP_DIR || undefined,'
  '';

  buildPhase = ''
    runHook preBuild

    # 等价于上游 postinstall（pnpmConfigHook 以 --ignore-scripts 安装）
    node scripts/link-cf-build-tools.mjs
    pnpm run build:packages

    pushd apps/desktop
    pnpm update:main-hash
    pnpm build:electron-vite

    electronDist=$(mktemp -d)
    cp -rL ${electron_44.unwrapped}/libexec/electron/. "$electronDist"/
    chmod -R u+w "$electronDist"
    find "$electronDist" -type d -exec chmod 755 {} +
    electronVersion=$(node -p "require('../../node_modules/electron/package.json').version")
    mkdir -p "$TMPDIR/electron-zip"
    (cd "$electronDist" && zip -qr "$TMPDIR/electron-zip/electron-v''${electronVersion}-linux-x64.zip" .)

    FOLO_ELECTRON_ZIP_DIR="$TMPDIR/electron-zip" \
      pnpm exec electron-forge package --platform=linux --arch=x64
    popd

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib $out/bin $out/share/applications
    cp -a apps/desktop/out/Folo-linux-x64 $out/lib/folo

    install -Dm644 apps/desktop/resources/icon.png \
      $out/share/icons/hicolor/512x512/apps/folo.png

    cat > $out/bin/folo <<'EOF'
    #!${stdenv.shell}
    # Electron 从导出 ELECTRON_RUN_AS_NODE 的 agent shell 启动时会退化成 Node，
    # 窗口不出现；清掉它。
    unset ELECTRON_RUN_AS_NODE
    # nixpkgs electron 包装器会设这个变量；脱离包装器直接跑 Electron 时缺了它
    # 会立刻 SIGILL。
    export CHROME_DEVEL_SANDBOX="@out@/lib/folo/chrome-sandbox"
    if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
      exec @out@/lib/folo/Folo --ozone-platform="''${FOLO_OZONE:-wayland}" "$@"
    fi
    exec @out@/lib/folo/Folo "$@"
    EOF
    substituteInPlace $out/bin/folo --subst-var out
    chmod +x $out/bin/folo

    cat > $out/share/applications/folo.desktop <<'EOF'
    [Desktop Entry]
    Name=Folo
    Comment=AI-powered RSS reader
    Exec=folo %U
    TryExec=folo
    Icon=folo
    Terminal=false
    Type=Application
    Categories=Network;News;
    StartupWMClass=folo
    EOF

    runHook postInstall
  '';

  meta = {
    description = "AI-powered RSS reader (yunforge/Folo fork with local Magpie AI)";
    homepage = "https://github.com/yunforge/Folo";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "folo";
  };
}
