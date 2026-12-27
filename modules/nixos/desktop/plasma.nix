# KDE Plasma 6 桌面环境 — 系统级配置
#
# 桌面聚合模块默认启用 Plasma；若主机也启用 Niri，SDDM 会同时提供两个会话。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mySystem.desktop.plasma;
  desktopCfg = config.mySystem.desktop;

  # KDE 会话用的 XDG autostart 替换 Exec（见下方 config 里的说明）：
  # KDE 下让路给 KWin 启动输入法，其它会话（niri）照旧 exec fcitx5，
  # 保留 systemd 单元托管与 restart/journal 工作流。
  fcitxAutostart = pkgs.writeShellScriptBin "fcitx5-autostart" ''
    if [ "''${XDG_CURRENT_DESKTOP:-}" = "KDE" ] || [ "''${XDG_SESSION_DESKTOP:-}" = "plasma" ]; then
      exit 0
    fi
    exec ${config.i18n.inputMethod.package}/bin/fcitx5
  '';

  # DrKonqi 6.8.4 的两个用户单元在默认依赖之外又写了反向 After：
  # cleanup.timer 默认 Before=timers.target 却带 After=timers.target；
  # sentry-postman.path 默认 Before=paths.target，却带 After=default.target
  #（default.target → basic.target → paths.target），停机时形成排序环。
  # drop-in 只能追加不能删依赖，故复制包内完整 unit 并只删掉该 After 行，
  # 经 systemd.packages 放进 /etc/systemd/user（优先于 profile 的
  # /run/current-system/sw/share/systemd/user）；PartOf/WantedBy 与
  # plasma-core.target.wants 链接仍由原包提供。
  drkonqiUserUnits = pkgs.runCommand "drkonqi-systemd-user-units" { } ''
    install -Dm644 ${pkgs.kdePackages.drkonqi}/share/systemd/user/drkonqi-coredump-cleanup.timer $out/lib/systemd/user/drkonqi-coredump-cleanup.timer
    sed -i '/^After=timers\.target$/d' $out/lib/systemd/user/drkonqi-coredump-cleanup.timer
    install -Dm644 ${pkgs.kdePackages.drkonqi}/share/systemd/user/drkonqi-sentry-postman.path $out/lib/systemd/user/drkonqi-sentry-postman.path
    sed -i '/^After=default\.target$/d' $out/lib/systemd/user/drkonqi-sentry-postman.path
  '';

  # KDE 的 kate 包同时提供 Kate（高级编辑器）与 KWrite（轻量记事本）。
  # 只移除 Kate 本体，保留 KWrite 及其依赖的 ktexteditor。
  kwritePackage = pkgs.kdePackages.kate.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      rm -f "$out/bin/kate" \
        "$out/share/applications/org.kde.kate.desktop" \
        "$out/share/metainfo/org.kde.kate.appdata.xml" \
        "$out"/share/man/man1/kate.1* \
        "$out"/share/man/*/man1/kate.1*
    '';
  });
in
{
  options.mySystem.desktop.plasma.enable = lib.mkEnableOption "KDE Plasma 6 桌面环境";

  config = lib.mkIf (cfg.enable && desktopCfg.enable) {
    # 安装 Plasma 6（Wayland 会话）。它会把 plasma-workspace 的会话加入
    # services.displayManager.sessionPackages，与 niri 的会话合并注册到 SDDM。
    services.desktopManager.plasma6.enable = true;

    # KDE 默认会装一大堆自家应用。本仓库已有等价工具，这里按包名排除重复/用不到的，
    # 只保留 Plasma 桌面本体与必要的集成组件（机制：plasma6 模块把这些放在
    # optionalPackages，用 environment.plasma6.excludePackages 按包名剔除）。
    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      konsole # 终端 → Ghostty（见 gui/apps/shared/ghostty.nix）
      dolphin # 文件管理器 → Bennu（见 desktop/default.nix）
      dolphin-plugins # 随 Dolphin 一并移除
      baloo-widgets
      kate # 默认含 Kate 与 KWrite；排除后仅重装 KWrite（见 kwritePackage）
      gwenview # 图片查看 → qView
      okular # 文档/PDF → Papers
      elisa # 音乐播放（仓库不装独立播放器）
      ark # 压缩包管理 → File Roller
      ffmpegthumbs # 视频缩略图（Dolphin 的缩略图能力一并排除）
      khelpcenter # 帮助中心
      krdp # 远程桌面服务端
      qrca # 二维码扫描
      discover # 软件中心（用 Nix，不需要；仅在 flatpak/fwupd 时才会装）
      plasma-workspace-wallpapers # 额外壁纸
      union # 实验性全局主题
      spectacle # 截图 → 下方按 OCR 语言重装，排除默认无语言数据版本
    ];

    # 默认 spectacle 的 tesseractLanguages = []，没有 tessdata，启动时 Tesseract
    # 报 “API returned no languages / No language data files found”。
    # 排除默认包后只安装带中英文 OCR 数据的同一版本，D-Bus 服务仍来自该包。
    # kwritePackage 为移除 Kate 后保留的 KWrite 记事本。
    environment.systemPackages = [
      (pkgs.kdePackages.spectacle.override {
        tesseractLanguages = [
          "eng"
          "chi_sim"
        ];
      })
      kwritePackage
    ];

    # plasma6 模块以 `mkDefault true` 打开 programs.kde-pim，会装进 KDE PIM 全家桶
    #（akonadi / KMail / Kontact / Merkuro）。本机不用邮件、日历、通讯录，整体关闭。
    programs.kde-pim.enable = false;

    # 登录默认进入 Plasma。冲突点：plasma6 模块自身以 `mkDefault "plasma"` 声明，
    # niri 模块以 `mkDefault "niri"` 声明，两个同优先级（1000）的 mkDefault 取值不同
    # 会直接报 conflicting definition values。这里用普通赋值（优先级 100）明确选
    # plasma，既压过两个 mkDefault，又只在启用 plasma 的主机上生效。
    services.displayManager.defaultSession = "plasma";

    # KConfig 先读取用户的 kwinrc；系统级默认值也适用于还没有选过输入法的账户。
    environment.etc."xdg/kwinrc".text = ''
      [Wayland]
      InputMethod=/run/current-system/sw/share/applications/org.fcitx.Fcitx5.desktop
    '';

    # niri 会话给子进程注入 QT_QPA_PLATFORMTHEME=gtk3（见 gui/desktop/linux/niri）。
    # 该变量若经 systemd user manager 跨会话残留到 Plasma，startplasma 会在 KWin
    # 建出 Wayland socket 前把它同步给 plasma-kwin_wayland：KWin 的 Qt 加载
    # libqgtk3.so，gtk_init 找不到 display 直接退出，wrapper 重启 10 次后登录失败。
    # startplasma 的环境脚本无法 unset 继承变量，必须显式导出空值：syncDBusEnvironment
    # 会把空值覆盖到 systemd/D-Bus，Qt 对空值回退到 KDE 平台主题。
    environment.etc."xdg/plasma-workspace/env/10-qt-platform-theme.sh".text = ''
      export QT_QPA_PLATFORMTHEME=
    '';

    # 输入法（fcitx5）在 KDE Wayland 下必须由 KWin 亲自拉起：KWin 只在 startSession
    # 时按 kwinrc `[Wayland] InputMethod` 用 QProcess 启动配置的命令，并给它一条专用
    # Wayland 连接（WAYLAND_SOCKET）；只有承担 input-method-v2 角色的那条连接，
    # text-input 上下文才会被送到 fcitx。若让 XDG autostart 的 systemd 单元先拉起一个
    # 普通 fcitx 实例，KWin 拿不到该角色，应用就只剩英文。故 KDE 会话让 autostart
    # 空转，交由 KWin 启动；niri 仍由 systemd 单元托管。
    # 覆盖包自带的 /run/current-system/sw/etc/xdg/autostart/…：XDG_CONFIG_DIRS 中
    # /etc/xdg 先于 /run/current-system/sw/etc/xdg，故本文件胜出。
    environment.etc."xdg/autostart/org.fcitx.Fcitx5.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Fcitx 5
      GenericName=Input Method
      Comment=Start Input Method
      Exec=${fcitxAutostart}/bin/fcitx5-autostart
      Icon=fcitx
      NoDisplay=true
      Terminal=false
      Categories=System;Utility;
      StartupNotify=false
      X-GNOME-AutoRestart=false
      X-GNOME-Autostart-Notify=false
      X-KDE-autostart-after=panel
      X-KDE-StartupNotify=false
    '';

    # KWin 的 NVIDIA workaround。KDE 光标主题/尺寸由 kcminputrc 决定，
    # 该文件由 HM 的 kde-appearance.nix 在激活时写入。
    #
    # `KWIN_DRM_NO_DIRECT_SCANOUT=1`：KWin 6.8 在 NVIDIA 上反复尝试 direct scanout，
    # 交换链缓冲区分配失败时会在「直扫」与「合成」两条管线之间来回切换，表现为外接屏
    # 亮度/伽马快速闪烁（KDE bug 527184）。关掉直扫强制走合成管线可消除闪烁，
    # 代价是少一条省电路径。已验证该变量生效时仍偶发 `Failed to allocate a graphics
    # buffer for a swapchain`，不能宣称消除全部同类日志，也不能单凭此日志断定走了直扫。
    #
    # 注意：必须同时关掉 enableDefaultPath —— 它会注入 NixOS 的最小 PATH，而 KWin
    # 单元靠继承会话 PATH 找 `/run/current-system/sw/bin/Xwayland`；用最小 PATH
    # 覆盖掉它会让 KWin 找不到 Xwayland 而静默挂起（表现是进 KDE 后黑屏）。
    systemd.user.services."plasma-kwin_wayland" = {
      overrideStrategy = "asDropin";
      enableDefaultPath = false;
      environment = {
        KWIN_DRM_NO_DIRECT_SCANOUT = "1";
        # 兜底：即使会话环境被其它会话污染，KWin 也不加载 libqgtk3（见上方
        # plasma-workspace/env 脚本的说明）。
        QT_QPA_PLATFORMTHEME = "";
      };
    };

    # Plasma 6.8 注销竞态（KDE bug 527660）：plasma-shutdown 的 logoutComplete()
    # 用 `plasma-workspace.target` 是否仍 active 判断是不是 systemd 会话；该 target
    # 此时已经停止，于是没执行 StopUnit graphical-session.target，旧 graphical target
    # 残留 active。下一次登录时 XDG autostart 只写 `After=graphical-session.target`，
    # 条件立即满足，plasma-fallback-session-restore 等应用会在 KWin 建出 Wayland
    # socket 前启动，Qt 初始化 wayland 插件失败并 SIGABRT。
    #
    # 让 graphical target 随 workspace target 一起停：下次登录 autostart 必须等
    # graphical target 重新到达，而它会等 plasma-workspace.target → plasma-core.target
    # （后者 After=plasma-kwin_wayland.service），因此不会再抢跑。
    systemd.user.targets."graphical-session" = {
      overrideStrategy = "asDropin";
      partOf = [ "plasma-workspace.target" ];
    };

    # 覆盖 DrKonqi 的 timer/path 单元以消除关闭排序环（见 drkonqiUserUnits）。
    systemd.packages = [ drkonqiUserUnits ];

    # 上游 kde-portals.conf 未声明 Lockdown 实现，xdg-desktop-portal 匹配到
    # gtk 时会记 last-resort fallback。保留上游文件全部设置，仅在缺少该键时
    # 于 [preferred] 精确增补一行；不改全局默认后端，也不影响 niri。
    environment.etc."xdg/xdg-desktop-portal/kde-portals.conf".source =
      pkgs.runCommand "kde-portals.conf" { }
        ''
          src=${pkgs.kdePackages.plasma-workspace}/share/xdg-desktop-portal/kde-portals.conf
          if grep -qE '^[[:space:]]*org\.freedesktop\.impl\.portal\.Lockdown[[:space:]]*=' "$src"; then
            cp "$src" "$out"
          else
            awk '
              /^\[/ {
                if ($0 == "[preferred]" && !inserted) {
                  print
                  print "org.freedesktop.impl.portal.Lockdown=gtk"
                  inserted = 1
                  next
                }
              }
              { print }
              END { if (!inserted) exit 1 }
            ' "$src" > "$out"
          fi
        '';
  };
}
