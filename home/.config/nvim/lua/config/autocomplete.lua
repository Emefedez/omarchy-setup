-- Autocompletado automático: por defecto activo salvo en markdown/texto; toggle por buffer (vim.b.auto_completion)
local M = {}

local prose = { markdown = true, text = true, gitcommit = true, plaintex = true, typst = true }

function M.enabled(buf)
  local override = vim.b[buf or 0].auto_completion
  if override ~= nil then
    return override
  end
  return not prose[vim.bo[buf or 0].filetype]
end

function M.toggle()
  local new = not M.enabled()
  vim.b.auto_completion = new
  vim.notify("Autocompletado " .. (new and "activado" or "desactivado"), vim.log.levels.INFO)
  pcall(function()
    if not new then
      require("blink.cmp").hide()
    end
  end)
  pcall(require("lualine").refresh)
end

return M
