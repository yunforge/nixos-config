# transel —— 划词翻译 / 截图 OCR（上游 pannanxu/transel）
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  makeWrapper,
  cmake,
  clang,
  gtk3,
  libappindicator-gtk3,
  fontconfig,
  freetype,
  libGL,
  libxkbcommon,
  wayland,
  libx11,
  libxcb,
  libxcb-util,
  libxcb-keysyms,
  libxcb-wm,
  libxcb-image,
  libxcb-render-util,
  libxcb-cursor,
  vulkan-loader,
  openssl,
  dbus,
  zstd,
  xdotool,
  espeak-ng,
  grim,
  slurp,
  wl-clipboard,
}:

rustPlatform.buildRustPackage {
  pname = "transel";
  version = "0.3.1";

  src = fetchFromGitHub {
    owner = "pannanxu";
    repo = "transel";
    rev = "14b01ae9248962373fa66eb8ba1abd1a75bfdcf2";
    hash = "sha256-gE94YUqFpusGD1FrIoeKwoC95xTj3dTe7LqqDyw9Zq4=";
  };

  cargoHash = "sha256-6+A6rOiol6YiDb6HYUpf0fFUWFwpBxh/LZpMJlBOOCA=";
  # 界面字体跟随系统：上游把 font_family 写死为虚拟族 `.SystemUIFont`，
  # Linux 上落到不含中文字体的回退栈。补丁改读 fontconfig 的 sans-serif 首选族。
  # 该补丁同时改 Cargo.toml / Cargo.lock（新增 yeslogic-fontconfig-sys），
  # 故须在 vendor 之前应用。
  cargoPatches = [ ./follow-system-font.patch ];
  patches = [ ./wayland-actions.patch ];

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    cmake
    clang
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    gtk3
    libappindicator-gtk3
    fontconfig
    freetype
    libGL
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcb-util
    libxcb-keysyms
    libxcb-wm
    libxcb-image
    libxcb-render-util
    libxcb-cursor
    vulkan-loader
    openssl
    dbus
    zstd
    xdotool
  ];

  postInstall = ''
    install -Dm644 ${./transel.desktop} $out/share/applications/transel.desktop
    install -Dm644 ${./transel.png} $out/share/icons/hicolor/256x256/apps/transel.png
  '';

  postFixup = ''
    patchelf "$out/bin/transel" --add-rpath ${
      lib.makeLibraryPath [
        libGL
        libappindicator-gtk3
        vulkan-loader
        wayland
      ]
    }
    wrapProgram "$out/bin/transel" --prefix PATH : ${
      lib.makeBinPath [
        espeak-ng
        grim
        slurp
        wl-clipboard
      ]
    }
  '';

  meta = with lib; {
    description = "Selection translator with screenshot OCR and multi-provider comparison";
    homepage = "https://github.com/pannanxu/transel";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "transel";
  };
}
