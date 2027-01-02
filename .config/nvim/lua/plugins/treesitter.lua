return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false, -- main ブランチは遅延ロード非対応
    build = ":TSUpdate",
    config = function()
      local ts = require("nvim-treesitter")
      -- パーサのビルドに tree-sitter CLI が必須 (無い環境ではインストールだけ skip)
      local can_install = vim.fn.executable("tree-sitter") == 1

      if can_install then
        -- 旧構文プラグイン (Dockerfile.vim / vim-slim / vim-hashicorp-tools /
        -- vim-log-highlighting) はここで一括代替
        ts.install({
          "lua", "vim", "vimdoc", "bash",
          "ruby", "slim",
          "terraform", "hcl",
          "dockerfile",
          "json", "yaml", "toml", "markdown", "markdown_inline",
          "git_config", "gitcommit", "gitignore",
        })
      end

      local function start(buf, lang)
        if not vim.api.nvim_buf_is_loaded(buf) or not pcall(vim.treesitter.start, buf, lang) then
          return false
        end
        if vim.treesitter.query.get(lang, "indents") then
          vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
        return true
      end

      -- ハイライト / インデントを有効化し、未導入のパーサは自動インストールする (旧 auto_install 相当)
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("treesitter_start", { clear = true }),
        callback = function(ev)
          local lang = vim.treesitter.language.get_lang(ev.match)
          if not lang or start(ev.buf, lang) or not can_install then
            return
          end
          if vim.list_contains(ts.get_available(), lang) then
            ts.install(lang):await(vim.schedule_wrap(function()
              start(ev.buf, lang)
            end))
          end
        end,
      })
    end,
  },
}
