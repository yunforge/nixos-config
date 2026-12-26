# 生产力 / 笔记 / 文献管理
{
  myLib,
  config,
  pkgs,
  ...
}:
let

  # nixpkgs 已固定 Electron 版本，无需 override。
  obsidian = pkgs.obsidian;

  # 思源默认经 Electron 绘制窗口圆角，KDE 下改为直角；其他会话保持默认。
  # 上游支持配置关闭圆角后移除本覆盖。
  siyuanSquare = (pkgs.siyuan.override { electron = pkgs.electron_43; }).overrideAttrs (
    _: previousAttrs: {
      postInstall = (previousAttrs.postInstall or "") + ''
        substituteInPlace $out/share/siyuan/resources/app/electron/main.js \
          --replace-fail \
            'new BrowserWindow({' \
            'new BrowserWindow({ ...(process.env.XDG_CURRENT_DESKTOP?.split(":").includes("KDE") ? { roundedCorners: false } : {}),'
      '';
    }
  );

  # 关闭 Obsidian 内置更新器：它会下载新版 asar 并优先加载，绕过 nixpkgs
  # 的打包改动。三处替换分别禁用更新开关与启动时的已下载 asar 优先分支；
  # 升级统一走 nixpkgs。
  # 根因与移除条件见 docs/quirks.md。
  obsidianNoUpdater = obsidian.overrideAttrs (
    _: previousAttrs: {
      postInstall = (previousAttrs.postInstall or "") + ''
        rm -rf obsidian-app
        asar extract $out/share/obsidian/app.asar obsidian-app
        substituteInPlace obsidian-app/main.js \
          --replace-fail "let disable = false;" "let disable = true;" \
          --replace-fail "disable = arg;" "disable = true;" \
          --replace-fail "if (version && (isV2MoreRecent(appVersion, version) || appVersion === version)) {" "if (false) {"
        rm -f $out/share/obsidian/app.asar
        asar pack obsidian-app $out/share/obsidian/app.asar
      '';
    }
  );
in
myLib.guiAppModule config "productivity" "启用生产力应用（笔记、文献管理等）" {
  home.packages = with pkgs; [
    zotero
    folo # AI RSS 阅读器（自维护包，见 pkgs/folo）
    anki
    dalibre # calibre 书库管理器（自维护包，见 pkgs/dalibre）
    xmind
    # Electron 45 的 clipboard.readText() 改为 Promise，思源 3.8.2 仍同步调用；
    # 固定到实测通过的 Electron 43。根因与移除条件见 docs/quirks.md。
    siyuanSquare # 笔记软件
    obsidianNoUpdater # 笔记软件（pkgs.obsidian 关掉内置更新器，见上方 let 块）
    typora # markdown 编辑器
  ];

  # 思源是 Electron 应用，Wayland app_id 为 org.b3log.siyuan；nixpkgs 的桌面
  # 条目没有 StartupWMClass，任务栏匹配不到图标。补上后即可命中 Icon=siyuan。
  # 生效需重新登录（KWin / niri 在会话启动时读取桌面条目）。
  xdg.desktopEntries.siyuan = {
    name = "SiYuan";
    comment = "Refactor your thinking";
    exec = "siyuan %U";
    icon = "siyuan";
    categories = [ "Utility" ];
    type = "Application";
    settings.StartupWMClass = "org.b3log.siyuan";
  };
}
