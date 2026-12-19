# Rules: Module Layout

- **One module per file**, returning a single table. Never define two modules in one file.
- Fixed top-to-bottom order:

      local config = require("grammar_vim.config")    -- 1. requires, alphabetical by module path
      local notify = require("grammar_vim.notify")

      local NAMESPACE = vim.api.nvim_create_namespace("grammar_vim")  -- 2. module constants (UPPER_SNAKE)

      ---@class grammar_vim.Suggestion ...           -- 3. type annotations used by this module

      local M = {}                                   -- 4. module table

      local function to_extmark_opts(suggestion)     -- 5. private local functions (Lua requires definition before use)
      end

      ---@param bufnr integer                        -- 6. public functions, annotated
      function M.render(bufnr) end

      return M                                       -- 7. always last

- **Private helpers are `local function`**, never `M._helper`. If a spec needs it, it's a public function of a smaller module.
- No top-level side effects in `lua/` modules (no `nvim_create_autocmd`, no `vim.keymap.set`, no `setup()` call at require time) — only constant definitions. Side effects happen in explicit functions.
- Cache `vim.api` / `vim.fn` lookups in locals only when profiling shows it matters — don't do it by habit.
- Multi-clause logic for the same concept stays contiguous in the file.
