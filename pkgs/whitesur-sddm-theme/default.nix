# WhiteSur SDDM 登录主题（vinceliuice，macOS Big Sur 风格）
#
# 取自 WhiteSur-kde 的 `sddm/WhiteSur-6.2`（Qt 6 / Plasma 6 变体），
# 只装深色 `WhiteSur-dark` 一套。运行时需要
# `plasma-workspace` / `libplasma` / `plasma5support` / `kirigami` /
# `qt5compat` / `qtsvg` 的 QML 模块，见 modules/nixos/desktop/sddm.nix 的
# `extraPackages`。
#
# Plasma 6.8 从 `org.kde.breeze.components` 删掉了 VirtualKeyboardLoader，
# 而本主题仍直接实例化它；缺类型时 greeter 会回退到内嵌主题。包内把
# `pkgs/sddm-virtualkeyboard/` 的 Wayland 实现装到主题目录，作为本地 QML 类型。
{
  lib,
  stdenvNoCC,
  whitesur-kde,
}:

stdenvNoCC.mkDerivation {
  pname = "whitesur-sddm-theme";
  inherit (whitesur-kde) version src;

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    dest="$out/share/sddm/themes/WhiteSur-dark"
    install -d "$dest"
    cp -r "$src/sddm/WhiteSur-6.2/." "$dest/"

    # 上游 install.sh 按变体拷背景与预览图，并把主题标识改成 WhiteSur-dark。
    cp "$src/sddm/images/background-dark.jpeg" "$dest/background.jpeg"
    cp "$src/sddm/images/preview-dark.jpeg" "$dest/preview.jpeg"
    sed -i "/^Name=/s/WhiteSur/WhiteSur-dark/" "$dest/metadata.desktop"
    sed -i "/^Theme-Id=/s/WhiteSur/WhiteSur-dark/" "$dest/metadata.desktop"
    sed -i "s/WhiteSur/WhiteSur-dark/g" "$dest/Main.qml"

    # 上游 Main.qml 把电源/重启等图标写死成发行版路径
    # /usr/share/sddm/themes/WhiteSur；NixOS 下主题在 store 里、该路径不存在，
    # 改为指向本主题的真实目录，否则图标全丢。
    sed -i "s|/usr/share/sddm/themes/WhiteSur-dark|$dest|g" "$dest/Main.qml"

    # screenModel 每个 view 只保留一项并铺满父视图，避免缩放后 geometry 过期；
    # 改用静态遮罩并直接绑定 uiVisible，保留原空闲隐藏与唤醒行为。
    substituteInPlace "$dest/Main.qml" \
      --replace-fail \
        'x: geometry.x; y: geometry.y; width: geometry.width; height: geometry.height' \
        'anchors.fill: parent' \
      --replace-fail '        WallpaperFader {
                visible: config.type === "image"
                anchors.fill: parent
                state: loginScreenRoot.uiVisible ? "on" : "off"
                source: wallpaper
                mainStack: mainStack
                footer: footer
                clock: clock
            }' \
        '        Rectangle {
                anchors.fill: parent
                visible: config.type === "image"
                color: "#80000000"
            }' \
      --replace-fail '            id: mainStack' \
        '            id: mainStack
                opacity: loginScreenRoot.uiVisible ? 1 : 0' \
      --replace-fail '            id: footer' \
        '            id: footer
                opacity: loginScreenRoot.uiVisible ? 1 : 0' \
      --replace-fail '            id: clock
                property Item shadow: clockShadow' \
        '            id: clock
                opacity: loginScreenRoot.uiVisible ? 1 : 0
                property Item shadow: clockShadow' \
      --replace-fail '            id: clockShadow' \
        '            id: clockShadow
                opacity: 0'

    # 上游主题 QML 的 Qt 6 运行告警：未配置项直接赋值 undefined、Connections
    # 旧信号语法、登录按钮作为布局子项却用 anchors、无键盘布局时取 longName；
    # P5Support 的 keystate 引擎已废弃，改用 Breeze 同款 KeyboardIndicator。
    substituteInPlace "$dest/Input.qml" \
      --replace-fail 'font.family: config.font' \
        'font.family: config.font || "Noto Sans"'

    substituteInPlace "$dest/KeyboardButton.qml" \
      --replace-fail \
        'keyboard.layouts[currentIndex].longName' \
        '(keyboard.layouts[currentIndex]?.longName ?? "")'

    substituteInPlace "$dest/Login.qml" \
      --replace-fail \
        'config.PasswordFieldPlaceholderText == "Password" ?' \
        'config.PasswordFieldPlaceholderText === undefined || config.PasswordFieldPlaceholderText == "Password" ?' \
      --replace-fail \
        'config.PasswordFieldCharacter == "" ?' \
        'config.PasswordFieldCharacter === undefined || config.PasswordFieldCharacter == "" ?' \
      --replace-fail 'onLoginFailed: {' \
        'function onLoginFailed() {' \
      --replace-fail 'id: loginButton' \
        'id: loginButton''\n            parent: passwordBox'

    substituteInPlace "$dest/Main.qml" \
      --replace-fail \
        'import org.kde.plasma.plasma5support 2.0 as P5Support' \
        'import org.kde.plasma.private.keyboardindicator as KeyboardIndicator' \
      --replace-fail \
        '    P5Support.DataSource {''\n            id: keystateSource''\n            engine: "keystate"''\n            connectedSources: "Caps Lock"''\n        }' \
        '    KeyboardIndicator.KeyState {''\n            id: capsLockState''\n            key: Qt.Key_CapsLock''\n        }' \
      --replace-fail \
        'keystateSource.data["Caps Lock"]["Locked"]' \
        'capsLockState.locked'

    # 本地 QML 类型：补上 Plasma 6.8 已移除的 VirtualKeyboardLoader
    install -m644 ${../sddm-virtualkeyboard}/VirtualKeyboardLoader.qml \
      ${../sddm-virtualkeyboard}/VirtualKeyboard_wayland.qml "$dest/"

    runHook postInstall
  '';

  meta = {
    description = "WhiteSur SDDM login theme (from WhiteSur-kde)";
    homepage = "https://github.com/vinceliuice/WhiteSur-kde";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
  };
}
