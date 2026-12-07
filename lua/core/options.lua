local opt = vim.opt

-- 行号
opt.number = true
opt.relativenumber = true

-- 缩进
opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true

-- 界面
opt.termguicolors = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.scrolloff = 8
-- winborder 是 0.11 新增的选项，旧版本直接设置会报错
if vim.fn.has("nvim-0.11") == 1 then
    vim.opt.winborder = "rounded"
end

-- 搜索
opt.ignorecase = true
opt.smartcase = true

-- 系统剪贴板
-- 不设置 g:clipboard：Neovim 内置 provider 会按运行环境自动选择
-- wl-copy（Wayland）/ xclip、xsel（X11）/ pbcopy（macOS）/ win32yank、lemonade（Windows、WSL）。
-- 手写 provider 会把编辑器绑死在 Wayland 上，X11、macOS、Windows 下复制粘贴直接失效。
vim.opt.clipboard = "unnamedplus"

-- 分屏
opt.splitright = true
opt.splitbelow = true

-- Leader
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
-- 保留隐藏buffer
vim.opt.hidden = true

vim.opt.formatoptions:remove({ "r", "o" })

-- 只在 fish 存在时改 shell。没有 fish 的机器（macOS 默认 zsh、Windows 默认 cmd）
-- 保持 Neovim 自己的默认值，否则 :!、system()、作业全部拿不到可用的 shell。
local shell = require("core.platform").shell()
if shell then
    vim.opt.shell = shell.shell
    vim.opt.shellcmdflag = shell.flag
end

-- nvim-treesitter 的旧 Vimscript API 已在 main 分支删除，
-- 继续用 nvim_treesitter#foldexpr() 会在 foldmethod=expr 时抛 E117。
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
