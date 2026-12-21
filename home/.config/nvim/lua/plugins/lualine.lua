-- Barra inferior discreta: una sola barra global, sin fondo, tenue y con pocas secciones
return {
  "nvim-lualine/lualine.nvim",
  opts = function(_, opts)
    local function dim(name)
      local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = "Comment", link = false })
      return ok and hl.fg or nil
    end
    local fg = string.format("#%06x", dim() or 0x565f89)
    local section = { fg = fg, bg = "NONE" }
    local theme = {}
    for _, mode in ipairs({ "normal", "insert", "visual", "replace", "command", "inactive" }) do
      theme[mode] = { a = section, b = section, c = section }
    end
    opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
      theme = theme,
      section_separators = "",
      component_separators = "",
      globalstatus = true,
    })
    opts.sections = {
      lualine_a = { { "mode", fmt = function(s) return s:sub(1, 1) end } },
      lualine_b = {},
      lualine_c = { { "filename", path = 0, symbols = { modified = "+", readonly = "RO" } } },
      lualine_x = {},
      lualine_y = {},
      lualine_z = {
        {
          function()
            return "\u{f013}"
          end,
          cond = function()
            return vim.bo.filetype == "markdown"
          end,
          on_click = function()
            require("config.md_pdf").settings()
          end,
        },
        {
          function()
            return "pdf"
          end,
          cond = function()
            return vim.bo.filetype == "markdown"
          end,
          on_click = function()
            require("config.md_pdf").render()
          end,
        },
        {
          function()
            return require("config.autocomplete").enabled() and "cmp" or "cmp off"
          end,
          on_click = function()
            require("config.autocomplete").toggle()
          end,
        },
        "location",
      },
    }
    opts.inactive_sections = nil
  end,
}
