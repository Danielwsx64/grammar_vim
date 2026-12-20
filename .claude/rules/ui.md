---
paths:
  - "lua/**/*.lua"
---
# Rules: UI (marks, navigation, pickers)

- **One namespace**: `vim.api.nvim_create_namespace("grammar_vim")`, created once in the module that owns rendering. Clearing a buffer is `nvim_buf_clear_namespace(bufnr, ns, 0, -1)` — never global.
- Suggestions are anchored with **extmarks** (`nvim_buf_set_extmark` with `end_row`/`end_col`, `hl_group`, `strict = false`). The extmark — not the stored range — is the source of truth for the current position after edits.
- Diagnostics are an *optional* rendering mode via `vim.diagnostic.set(ns, bufnr, ...)` with `source = "grammar_vim"`; don't duplicate the same suggestion as both extmark highlight and diagnostic unless the user opts in.
- **Stale suggestions**: before applying, read the text under the extmark; if it no longer equals `suggestion.original`, refuse with a clear message and drop the mark.
- Apply edits with `nvim_buf_set_text` (single undo step per apply; `undojoin` is never used across user actions).
- **Highlight groups** are defined with `default = true` linking to standard groups (one per category: `GrammarVimCorrectness` → `DiagnosticUnderlineError`, …, plus `GrammarVimSign<Category>` for the sign column) so colorschemes and users can override. Re-apply on `ColorScheme`.
- Navigation (`next`/`prev`) is ordered by position, wraps around (configurable), and moves the cursor with `nvim_win_set_cursor`.
- Previews/floats use `vim.lsp.util.open_floating_preview` or a scratch buffer (`buftype=nofile`, `bufhidden=wipe`) and close on `CursorMoved`.
- Pickers: `vim.ui.select` is the built-in fallback; the Telescope extension (`lua/telescope/_extensions/grammar_vim.lua`) is loaded only by Telescope itself.
- Never change user options (`spell`, `conceallevel`, …) globally; window/buffer-local and restored if the plugin set them.
