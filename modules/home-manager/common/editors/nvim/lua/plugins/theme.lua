-- 取自 omarchy 的 themes/catppuccin/neovim.lua（Omarchy 3.8 遗留格式）。
return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    -- 亮/暗跟随终端：Neovim 0.13 的 TUI 启动时用 OSC 11 查询终端背景色并自动设
    -- vim.o.background（不要再显式设 background，否则内建检测要让位）。
    -- flavour = "auto" 按 background 选色；映射到与 ghostty / bat / yazi 同族的
    -- Frappe / Latte（catppuccin 默认暗色是 mocha，与 Catppuccin Frappe 终端不搭）。
    opts = {
      flavour = "auto",
      background = {
        light = "latte",
        dark = "frappe",
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      -- 不能写 "catppuccin"：Neovim 0.13 自带的 colors/catppuccin.vim 会先命中
      -- （内置版按 background 在 Latte / Mocha 间切），插件配色不会加载。
      -- "catppuccin-nvim" 是插件自己的 colors 入口（调 load() 不写死 flavour），
      -- 仍由上面的 opts 按 vim.o.background 选 Frappe / Latte。
      colorscheme = "catppuccin-nvim",
    },
  },
}
