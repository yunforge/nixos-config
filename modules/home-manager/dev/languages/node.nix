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

  # Volta 默认从 nodejs.org 下载 Node，而 server 主机默认不走代理。
  # hooks.json 把版本索引与发行包重定向到中科大镜像（目录结构同 nodejs.org/dist）。
  home.file.".volta/hooks.json".text = ''
    {
      "node": {
        "index": {
          "template": "https://mirrors.ustc.edu.cn/node/index.json"
        },
        "distro": {
          "template": "https://mirrors.ustc.edu.cn/node/v{{version}}/{{filename}}"
        }
      }
    }
  '';

  # volta install node@26
  home.packages = with pkgs; [
    volta # Node.js 版本管理器
    pnpm # 包管理器
    vitejs # 构建工具
    biome # 格式化、代码检查（JS/TS/JSON/CSS/HTML/GraphQL）
    # LazyVim 的 markdown extra 仍调用 prettier；Biome 不支持 Markdown。
    prettier # Markdown / YAML 格式化
    vtsls # JS/TS 语言服务器
    astro-language-server
    svelte-language-server
    angular-language-server
  ];
}
