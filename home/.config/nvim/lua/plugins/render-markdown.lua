-- Renderizado de markdown (cajas de código, encabezados, listas) en normal; en insert se ve el texto crudo
return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = { "markdown" },
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.icons" },
  opts = {
    render_modes = { "n", "c", "t" },
    code = {
      sign = false,
      border = "thin",
      width = "block",
      left_pad = 1,
      right_pad = 1,
    },
    win_options = { conceallevel = { default = 0, rendered = 3 } },
    heading = { sign = false },
    checkbox = { enabled = true },
  },
}
