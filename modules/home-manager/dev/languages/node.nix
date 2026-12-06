{
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "node" "启用 Node.js 开发环境" {
  home.file.".npmrc".text = ''
    registry=https://registry.npmmirror.com/
  '';

  home.sessionPath = [ "${config.home.homeDirectory}/.volta/bin" ];

  # volta install node@26
  home.packages = with pkgs; [
    volta # Node.js 版本管理器
    pnpm # 包管理器
    vitejs # 构建工具
    biome # 格式化、代码检查
    vtsls # JS/TS 语言服务器
    astro-language-server
    svelte-language-server
    angular-language-server
  ];
}
