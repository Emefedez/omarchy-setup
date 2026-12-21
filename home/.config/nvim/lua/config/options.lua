-- Options are automatically loaded before lazy.nvim startup.
require("config.remote_clipboard").setup()

vim.opt.relativenumber = false
vim.g.autoformat = false
vim.opt.spell = false

-- Wrap visual: las líneas continuadas mantienen la indentación del párrafo
vim.opt.wrap = true
vim.opt.linebreak = true
vim.opt.breakindent = true
vim.opt.breakindentopt = "min:20"

-- Barra inferior mínima: sin línea de comandos reservada, una sola statusline global
vim.opt.cmdheight = 0
vim.opt.laststatus = 3
vim.opt.showmode = false
vim.opt.ruler = false
