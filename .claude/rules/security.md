---
paths:
  - "lua/**/*.lua"
  - "plugin/**/*.lua"
---
# Rules: Security & Privacy

- **API keys come only from** an environment variable (`ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENAI_API_KEY`, configurable name) or a user `api_key_cmd` (e.g. `{ "pass", "show", "anthropic" }`) run with `vim.system`. A literal `api_key = "sk-..."` option is not supported — don't encourage keys in dotfiles.
- **Never** log, `notify`, `vim.print`, persist, or include in an error message: the API key, request headers, or the **buffer contents / prompt / raw response**. A debug log (opt-in) may record provider, status, timings and counts only.
- Pass headers that carry secrets to curl via stdin or a `--config` temp file with `0600` permissions, never as argv (visible in `ps`). Delete temp files in the exit callback.
- **No shell string interpolation.** `vim.system` with an argument list only; never build commands with `..` into `sh -c`.
- HTTPS endpoints only by default; a plain `http://` base URL is allowed only for localhost providers (Ollama).
- Never `loadstring`/`load` any text from the LLM response or the buffer. Model output is untrusted data: validate, then use as plain text.
- Text sent to the provider is exactly the buffer range the user asked to check — never other buffers, file paths, or environment details.
