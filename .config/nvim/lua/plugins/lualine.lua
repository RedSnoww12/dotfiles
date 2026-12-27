return {
  "nvim-lualine/lualine.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons", "catppuccin/nvim" }, -- icônes si tu les veux
  config = function()
    require("lualine").setup({
      options = {
        theme = "catppuccin-nvim",
        icons_enabled = true,
        section_separators = "",
        component_separators = "",
      },
    })
  end
}

