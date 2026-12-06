{
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "go" "启用 Go 开发环境" {
  home.sessionVariables.GOPROXY = "https://goproxy.cn|https://mirrors.aliyun.com/goproxy|direct";

  home.packages = with pkgs; [
    go
    gopls # go lsp
  ];

  # 默认 GOPATH 是 ~/go，会在家目录顶层生成目录；改到 ~/Apps/go，
  # 模块缓存（pkg/mod）与 go install 的二进制（bin）都收在它下面。
  home.sessionVariables.GOPATH = "${config.home.homeDirectory}/Apps/go";
  home.sessionPath = [ "${config.home.homeDirectory}/Apps/go/bin" ];
}
