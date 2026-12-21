-- Renderiza el markdown del buffer a PDF y lo abre (usa ~/.local/bin/md2pdf)
local M = {}

M.defaults = { dark = false, font_size = 11, line_height = 1.55, margin = 20, font = "Noto Sans", paper = "A4" }
local state_file = vim.fn.stdpath("state") .. "/md_pdf.json"

function M.load()
  local ok, data = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(state_file), "\n"))
  end)
  M.opts = vim.tbl_extend("force", M.defaults, ok and data or {})
  return M.opts
end

function M.persist()
  vim.fn.writefile({ vim.json.encode(M.opts) }, state_file)
end

M.load()


local function build_cmd(file)
  local o = M.opts
  local cmd = {
    vim.fn.expand("~/.local/bin/md2pdf"), file,
    "--font-size", tostring(o.font_size), "--line-height", tostring(o.line_height),
    "--margin", tostring(o.margin), "--font", o.font, "--paper", o.paper,
  }
  if o.dark then
    table.insert(cmd, "--dark")
  end
  return cmd
end

-- Renderiza el buffer a un PDF temporal y lo abre; el temporal se borra al cerrar el visor
function M.render()
  if vim.bo.filetype ~= "markdown" then
    return vim.notify("Solo para markdown", vim.log.levels.WARN)
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    return vim.notify("Guarda el archivo primero", vim.log.levels.WARN)
  end
  if vim.bo.modified then
    vim.cmd("silent update")
  end
  vim.notify("Renderizando PDF…")
  vim.system(build_cmd(file), { text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        vim.notify("md2pdf falló: " .. (res.stderr or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

-- Guarda un PDF junto al markdown (solo cuando se pide explícitamente); renderiza directo al destino
function M.save()
  local file = vim.api.nvim_buf_get_name(0)
  if vim.bo.filetype ~= "markdown" or file == "" then
    return vim.notify("Solo para un archivo markdown guardado", vim.log.levels.WARN)
  end
  local dest = vim.fn.fnamemodify(file, ":r") .. ".pdf"
  local cmd = build_cmd(file)
  vim.list_extend(cmd, { "--out", dest })
  vim.system(cmd, { text = true }, function(res)
    vim.schedule(function()
      if res.code == 0 then
        vim.notify("PDF guardado en " .. dest)
      else
        vim.notify("md2pdf falló: " .. (res.stderr or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

-- Menú de ajustes (engranaje de la barra): cada entrada cambia un valor y se recuerda entre sesiones
function M.settings()
  local o = M.opts
  local items = {
    { label = "Tema", value = function() return o.dark and "oscuro" or "claro" end, set = function() o.dark = not o.dark end },
    { label = "Tamaño de letra (pt)", value = function() return o.font_size end, num = "font_size" },
    { label = "Interlineado", value = function() return o.line_height end, num = "line_height" },
    { label = "Margen (mm)", value = function() return o.margin end, num = "margin" },
    { label = "Fuente", value = function() return o.font end, str = "font" },
    { label = "Papel", value = function() return o.paper end, set = function() o.paper = o.paper == "A4" and "Letter" or "A4" end },
    { label = "Restablecer valores", value = function() return "" end, set = function() M.opts = vim.deepcopy(M.defaults); o = M.opts end },
    { label = "Guardar PDF junto al markdown", value = function() return "" end, action = M.save },
  }
  vim.ui.select(items, {
    prompt = "Ajustes PDF",
    snacks = { win = { input = { keys = { ["<Esc>"] = { "cancel", mode = { "i", "n" } } } } } },
    format_item = function(it)
      local v = tostring(it.value())
      return v == "" and it.label or (it.label .. ": " .. v)
    end,
  }, function(it)
    if not it then
      return
    end
    if it.action then
      return it.action()
    end
    local function done()
      M.persist()
      pcall(require("lualine").refresh)
      vim.schedule(M.settings)
    end
    if it.set then
      it.set()
      done()
    else
      local key = it.num or it.str
      vim.ui.input({
        prompt = it.label .. ": ",
        default = tostring(M.opts[key]),
        win = { keys = { i_esc = { "<Esc>", "cancel", mode = "i" } } },
      }, function(input)
        if input and input ~= "" then
          M.opts[key] = it.num and (tonumber(input) or M.opts[key]) or input
          done()
        end
      end)
    end
  end)
end

return M
