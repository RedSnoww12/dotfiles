return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "master", -- "main" is an incompatible rewrite (needs nvim 0.12+)
    build = ":TSUpdate",
    config = function()
      local config = require("nvim-treesitter.configs")
      config.setup({
        auto_install = true,
        highlight = { enable = true },
        indent = { enable = true },
      })
    end
  }
}
