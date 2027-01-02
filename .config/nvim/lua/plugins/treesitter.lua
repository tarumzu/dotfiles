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

      -- インストール中の言語。重ねて実行すると終わるまで操作が固まるため、同じ処理の完了を待つ
      local tasks = {}
      local function install(langs)
        local task = ts.install(langs)
        for _, lang in ipairs(langs) do
          tasks[lang] = task
        end
      end

      if can_install then
        -- 旧構文プラグイン (Dockerfile.vim / vim-slim / vim-hashicorp-tools /
        -- vim-log-highlighting) はここで一括代替
        install({
          "lua", "vim", "vimdoc", "bash",
          "ruby", "slim",
          "terraform", "hcl",
          "dockerfile",
          "json", "yaml", "toml", "markdown", "markdown_inline",
          "git_config", "gitcommit", "gitignore",
        })
      end

      local function start(buf, lang)
        -- クエリが無くても開始は成功し、色だけ消える。query.get は「無い」を記憶するので get_files で見る
        if
          not vim.api.nvim_buf_is_loaded(buf)
          or #vim.treesitter.query.get_files(lang, "highlights") == 0
          or not pcall(vim.treesitter.start, buf, lang)
        then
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
          if not tasks[lang] then
            if not vim.list_contains(ts.get_available(), lang) then
              return
            end
            install({ lang })
          end
          tasks[lang]:await(vim.schedule_wrap(function()
            tasks[lang] = nil
            start(ev.buf, lang)
          end))
        end,
      })
    end,
  },
}
