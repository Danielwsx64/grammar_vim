---
paths:
  - "lua/grammar_vim/providers/**"
  - "lua/grammar_vim/prompt*.lua"
---
# Rules: LLM Providers

## Adapter contract

- One file per provider: `lua/grammar_vim/providers/<name>.lua` (`anthropic`, `gemini`, `openai`, `ollama`, …), registered by name in `grammar_vim.providers` (lazy `require` by name, no eager loading).
- Each adapter implements the `grammar_vim.Provider` class and **only** translates:
  - `build_request(prompt, provider_opts) -> grammar_vim.HttpRequest` (url, headers, JSON body) — pure, no I/O.
  - `parse_response(status, body) -> grammar_vim.Suggestion[]|nil, err` — pure, no I/O.
- HTTP transport (curl via `vim.system`), timeouts, cancellation, and error-kind mapping live **once** in `grammar_vim.http`, not per provider.
- Adapters never touch buffers, extmarks, or notify. Pure functions ⇒ testable with fixture JSON.
- Model names, endpoints and API versions are config with sensible defaults — never hard-coded only.

## Normalized suggestion schema

Every provider returns the same shape; the rest of the plugin knows nothing about providers:

    ---@class grammar_vim.Suggestion
    ---@field id string            stable within one check run
    ---@field kind "spelling"|"grammar"|"style"|"clarity"|"tone"
    ---@field severity "error"|"warning"|"hint"
    ---@field range { start_row: integer, start_col: integer, end_row: integer, end_col: integer }  0-based, end-exclusive
    ---@field original string      exact text the range covered when checked
    ---@field replacement string|nil
    ---@field message string       short human explanation

## Prompt & response

- The prompt asks for **strict JSON** matching the schema (use provider-native JSON mode / structured output / tool schema when available). The model reports the **original text** and line; the plugin computes byte columns itself by locating `original` in that line — never trust model-provided columns.
- Response parsing is defensive: `pcall(vim.json.decode, ...)`, validate every field, **drop** invalid items (count them for a debug log), never crash on a malformed item.
- Prompts live in one module (`grammar_vim.prompt`), are versioned/testable strings, and include only the text being checked plus user-configured language/style instructions.
- Large buffers are chunked by paragraphs with a configurable max size; results are merged with row offsets.
