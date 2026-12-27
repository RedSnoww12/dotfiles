-- Parsers installed up front; any other supported language is installed
-- the first time one of its files is opened.
local languages = {
  "bash", "css", "diff", "dockerfile", "git_config", "git_rebase", "gitattributes",
  "gitcommit", "gitignore", "groovy", "helm", "html", "ini", "java", "javascript",
  "jsdoc", "json", "json5", "lua", "luadoc", "luap", "make", "markdown",
  "markdown_inline", "pem", "printf", "prisma", "python", "query", "regex", "ron",
  "rust", "sql", "ssh_config", "terraform", "toml", "tsx", "typescript",
  "vim", "vimdoc", "xml", "yaml",
}

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main", -- needs Neovim 0.12+ and the tree-sitter CLI
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local ts = require("nvim-treesitter")
      vim.g.treesitter_languages = languages -- also used by install.sh
      ts.install(languages)

      local function enable(buf, lang)
        if not vim.api.nvim_buf_is_valid(buf) or not pcall(vim.treesitter.start, buf, lang) then
          return
        end
        if vim.treesitter.query.get(lang, "indents") then
          vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
      end

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("treesitter_enable", { clear = true }),
        callback = function(args)
          local lang = vim.treesitter.language.get_lang(args.match)
          if not lang then
            return
          end
          if vim.treesitter.language.add(lang) then
            enable(args.buf, lang)
          elseif vim.list_contains(ts.get_available(), lang) then
            ts.install(lang):await(function()
              vim.schedule(function()
                enable(args.buf, lang)
              end)
            end)
          end
        end,
      })
    end,
  },
}
