---
paths:
  - "lua/**/*.lua"
---
# Rules: Async

The editor must **never freeze** while an LLM request runs.

- Spawn processes with `vim.system(cmd_list, opts, on_exit)` — always the **argument list** form, never a shell string, never `vim.fn.system` / `io.popen` / `os.execute` for request paths.
- **Never call `:wait()`** on a request job outside specs.
- `on_exit` and `vim.uv` callbacks run in a fast event context: **wrap any Neovim API call in `vim.schedule`** (or use `vim.schedule_wrap`). Public async functions document "calls `on_done` on the main loop" and guarantee it.
- Callbacks receive `(err, value)` — error first, consistent across the codebase.
- **Every request is cancellable.** Keep the `vim.SystemObj` per buffer; a new check on the same buffer kills the previous one (`:kill(15)`); `:Grammar cancel` and `BufUnload`/`BufWipeout` kill it too.
- Always pass a `timeout` (from config) to `vim.system`.
- After an async result arrives, **re-validate** before touching the buffer: `nvim_buf_is_valid`, and compare `b:changedtick` captured at request time — if the buffer changed, re-anchor or drop suggestions (see `ui.md`).
- Large payloads go over stdin (`opts.stdin`) or a temp file, never the argv (ARG_MAX and `ps` visibility — see `security.md`).
- Show progress non-intrusively (a single `notify` or statusline hook), never a blocking prompt.
