-- blink.cmp: el menú automático depende de config.autocomplete (toggle por buffer); <C-Space> lo abre a mano
return {
  "saghen/blink.cmp",
  opts = {
    completion = {
      menu = {
        auto_show = function()
          return require("config.autocomplete").enabled()
        end,
      },
      ghost_text = {
        enabled = function()
          return require("config.autocomplete").enabled()
        end,
      },
    },
  },
  keys = {
    { "<leader>uc", function() require("config.autocomplete").toggle() end, desc = "Toggle auto-completion" },
  },
}
