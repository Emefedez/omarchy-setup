-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Indentar/desindentar selección con Tab / Shift-Tab manteniendo la selección
vim.keymap.set("x", "<Tab>", ">gv", { desc = "Indent selection" })
vim.keymap.set("x", "<S-Tab>", "<gv", { desc = "Unindent selection" })

-- Markdown -> PDF (también disponible como botón "pdf" en la barra inferior)
vim.keymap.set("n", "<leader>mp", function()
  require("config.md_pdf").render()
end, { desc = "Markdown to PDF" })
vim.keymap.set("n", "<leader>mP", function()
  require("config.md_pdf").save()
end, { desc = "Save last rendered PDF next to markdown" })
vim.keymap.set("n", "<leader>ms", function()
  require("config.md_pdf").settings()
end, { desc = "Markdown PDF settings" })
