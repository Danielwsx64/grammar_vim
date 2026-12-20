---
paths:
  - "lua/**/*.lua"
  - "plugin/**/*.lua"
---
# Rules: Errors

- **Expected failures return `nil, err_message`** (or `false, err`). The message is a short English sentence without a trailing period. Callers check and propagate.
- `error()` / `assert()` are only for **programmer errors** (wrong argument types — prefer `vim.validate`) — never for user-facing failures (no API key, HTTP 401, malformed LLM response, buffer changed).
- **`pcall` / `xpcall` only at boundaries**: command and `<Plug>` handlers, provider response decoding (`pcall(vim.json.decode, body)`), optional `require`. Not sprinkled through the core.
- **All user-facing messages go through `grammar_vim.notify`** (wraps `vim.notify` with the `[grammar_vim]` title and levels). Never call `vim.notify`, `print`, or `nvim_err_writeln` directly elsewhere.
- One notification per failure — the boundary that catches it notifies; inner layers only return the error.
- HTTP / provider errors are mapped to a stable set of kinds (`auth`, `rate_limited`, `network`, `bad_request`, `unavailable`, `bad_response`, `timeout`, `cancelled`; `cancelled` is never shown) before reaching the UI so the message is actionable ("Claude rejected the API key — check ANTHROPIC_API_KEY").
- Error messages **never** contain the API key or buffer text (see `security.md`).
