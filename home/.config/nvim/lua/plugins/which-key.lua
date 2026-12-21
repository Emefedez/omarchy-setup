-- which-key: sin popup automático en modo visual/select; en visual se abre a mano con <leader>?
return {
  "folke/which-key.nvim",
  opts = {
    triggers = {
      { "<auto>", mode = "nioct" },
    },
  },
  keys = {
    {
      "<leader>?",
      function()
        require("which-key").show({ mode = "x", global = true })
      end,
      mode = "x",
      desc = "Which-key (visual)",
    },
  },
}
