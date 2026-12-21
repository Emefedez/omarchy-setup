-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- LazyVim activa el corrector ortográfico en text/markdown/gitcommit (subrayados rojo/amarillo); desactivarlo
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("no_spell", { clear = true }),
  pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
  callback = function()
    vim.opt_local.spell = false
  end,
})

-- Conceal (oculta ``` y [] en markdown): activo en normal, pero en insert se ven todos los caracteres
local conceal_group = vim.api.nvim_create_augroup("conceal_by_mode", { clear = true })
vim.api.nvim_create_autocmd("InsertEnter", {
  group = conceal_group,
  callback = function()
    vim.w.saved_conceallevel = vim.wo.conceallevel
    vim.wo.conceallevel = 0
  end,
})
vim.api.nvim_create_autocmd("InsertLeave", {
  group = conceal_group,
  callback = function()
    vim.wo.conceallevel = vim.w.saved_conceallevel or 2
  end,
})
