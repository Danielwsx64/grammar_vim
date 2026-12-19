# Rules: Control Flow

- `if` alone is fine. **Never nest conditionals** — no `if` inside an `if` branch, no `if` inside a loop body inside an `if`. Extract a `local function` instead.
- **Early return over `else`.** Guard clauses at the top:

      local function apply(bufnr, suggestion)
        if not vim.api.nvim_buf_is_valid(bufnr) then
          return nil, "buffer is gone"
        end
        if is_stale(bufnr, suggestion) then
          return nil, "suggestion no longer matches the text"
        end
        replace_range(bufnr, suggestion)
        return true
      end

- **Anonymous functions count too.** An `if`-chain inside a callback passed to `vim.tbl_filter`, `vim.iter():map`, `on_exit`… extracts into a named `local function`.
- Dispatch on a kind/name with a lookup table, not an `if/elseif` ladder over strings.
- Prefer `vim.iter` pipelines for multi-step collection transforms; plain `for` is fine for one step.
- Don't rely on `a and b or c` when `b` can be `false`/`nil` — write the `if`.
- Don't mutate a table while iterating it with `pairs`.
- Lua arrays are 1-based; Neovim API positions are **0-based** rows/cols (extmarks, `nvim_buf_set_text`) except where documented 1-based (`nvim_win_get_cursor` row). Name variables `row0`/`col0` only if both bases coexist in one function — otherwise convert at the boundary and stay in one base.
