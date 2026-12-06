{
  myLib,
  config,
  pkgs,
  ...
}:
myLib.languageModule config "go" "启用 Go 开发环境" {
  home.sessionVariables.GOPROXY = "https://goproxy.cn|https://mirrors.aliyun.com/goproxy|direct";

  home.packages = with pkgs; [
    go # SDK：编译、gofmt、go modules、测试
    gopls # 语言服务器：补全、跳转、重构
    delve # 调试器：命令名 dlv
    gotools # 提供 goimports
    gofumpt # 更严格的 go 格式化器；LazyVim 的默认顺序是 goimports → gofumpt
    golangci-lint # 静态检查（nvim-lint 的 golangcilint 源）
  ];
}
