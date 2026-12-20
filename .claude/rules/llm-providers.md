---
paths:
  - "lua/grammar_vim/providers/**"
  - "lua/grammar_vim/prompt*.lua"
---
# Rules: LLM Providers

## Adapter contract

- One file per provider: `lua/grammar_vim/providers/<name>.lua` (`anthropic`, `gemini`, `openai`, `ollama`, …), registered by name in `grammar_vim.providers` (lazy `require` by name, no eager loading).
- Each adapter implements the `grammar_vim.Provider` class and **only** translates:
  - `build_request(prompt, provider_config, api_key) -> grammar_vim.HttpRequest` (url, headers, JSON body) — pure, no I/O.
  - `parse_response(status, body) -> grammar_vim.Finding[]|nil, err` — pure, no I/O.
- HTTP transport (curl via `vim.system`), timeouts, cancellation, and error-kind mapping live **once** in `grammar_vim.http`, not per provider.
- Adapters never touch buffers, extmarks, or notify. Pure functions ⇒ testable with fixture JSON.
- Model names, endpoints and API versions are config with sensible defaults — never hard-coded only (`model`, `base_url`, `api_version`).

## Normalized suggestion schema

Adapters return unanchored findings; `grammar_vim.anchor` turns them into suggestions. The rest of the plugin knows nothing about providers:

    ---@class grammar_vim.Finding    what the adapter returns (via grammar_vim.findings.from_payload)
    ---@field line integer          1-based, relative to the text sent
    ---@field original string       exact single-line fragment the model flagged
    ---@field fix grammar_vim.FixKind  "replace"|"delete"|"none"
    ---@field replacement string    "" unless fix is "replace"
    ---@field category grammar_vim.Category
    ---@field message string        short human explanation

    ---@class grammar_vim.Suggestion
    ---@field id string             stable within one check run
    ---@field category grammar_vim.Category   "correctness"|"clarity"|"engagement"|"delivery"|"false_friend"
    ---@field range { start_row: integer, start_col: integer, end_row: integer, end_col: integer }  0-based, end-exclusive
    ---@field original string       exact text the range covered when checked
    ---@field fix grammar_vim.FixKind
    ---@field replacement string|nil  set only when fix is "replace"
    ---@field message string        short human explanation

The response JSON schema lives once in `grammar_vim.prompt.response_schema()` and is strict-mode compatible (every property required, `additionalProperties = false`).

## Prompt & response

- The prompt asks for **strict JSON** matching the schema (use provider-native JSON mode / structured output / tool schema when available). The model reports the **original text** and line; the plugin computes byte columns itself by locating `original` in that line — never trust model-provided columns.
- Response parsing is defensive: `pcall(vim.json.decode, ...)`, validate every field, **drop** invalid items (count them for a debug log), never crash on a malformed item.
- Prompts live in one module (`grammar_vim.prompt`), are versioned/testable strings, and include only the text being checked plus user-configured language/style instructions.
- Large buffers are chunked by paragraphs with a configurable max size; results are merged with row offsets.
