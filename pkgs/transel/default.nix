# transel —— 划词翻译 / 截图 OCR（上游 pannanxu/transel）
deps@{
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
    rev = "f7d901b1d363078809b792e76a8f345a2248c73f";
    hash = "sha256-3JN/RxbXPNm7Ja14vWSr2oHzgGOxYUcA6YRG4jjk0nI=";
  };

  cargoHash = "sha256-6+A6rOiol6YiDb6HYUpf0fFUWFwpBxh/LZpMJlBOOCA=";
  patches = [
    ./wayland-actions.patch
    ./onnxruntime-symlink.patch
  ];

  # 字体单测在 fixup 前运行，preCheck 用 LD_LIBRARY_PATH 让测试程序找到 dlopen 的 fontconfig。
  preCheck = ''
    export LD_LIBRARY_PATH="${
      lib.makeLibraryPath [ fontconfig ]
    }''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  '';

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    cmake
    clang
    rustPlatform.bindgenHook
  ];

  # GTK + 托盘；图形栈（字体 / GL / Wayland / X11）与 disktree 共用同一份清单
  buildInputs = [
    gtk3
    libappindicator-gtk3
  ]
  ++ ((import ../lib).libSets deps).winit
  ++ [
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
        # 界面字体跟随系统，程序运行时 dlopen libfontconfig.so.1。
        # 安装后的程序在 postFixup 加入 fontconfig 的 RUNPATH。
        fontconfig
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
