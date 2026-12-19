This is **grammar_vim**, a Neovim plugin (Lua) that brings a Grammarly-like experience into the editor: a keybind sends the current buffer to an LLM the user configures (Claude, Gemini, OpenAI, …), the plugin marks errors and suggestions in the buffer, and the user navigates, applies or dismisses them (keybinds + an optional Telescope picker).

All code, comments, annotations, test descriptions, and commit/PR messages are in **English. No exceptions.**

After finishing any change, run `make check` (StyLua check, selene, lua-language-server type check, busted). Resolve every issue before declaring the work done.

## Target platform

- **Neovim ≥ 0.11.** Use the modern APIs (`vim.system`, `vim.uv`, `vim.validate` positional form, `vim.diagnostic`, extmarks). No Vimscript in new code.
- **Zero required runtime dependencies.** HTTP goes through `curl` via `vim.system`. Telescope is an *optional* integration — the plugin must work without it.

## Comments — code must describe itself

**Do not write comments that narrate *what* the code does.** A `--` comment is allowed only for a genuinely non-obvious *why*. **LuaCATS annotations (`---@class`, `---@param`, `---@return`, `---@type`) are required on the public API** — they are types, not prose, and feed the type checker and the generated vimdoc. Full rule: `.claude/rules/docs.md`.

## Secrets & privacy

API keys come only from environment variables or a user-supplied `api_key_cmd`. **Never** log, notify, persist or write an API key or the buffer contents anywhere. Full rule: `.claude/rules/security.md`.

## Pull requests — title and description

Write for a reader who wants to understand the change without opening the diff.

- **Title:** one plain sentence, ≤ 72 characters, imperative, naming the user-facing outcome ("Jump to the next suggestion with a keybind"). No `feat:`-style prefixes.
- **Body follows `.github/pull_request_template.md`:** **Why** (1–3 sentences), **What changes** (1–3 sentences + up to 5 bullets), **Links** (`Closes #<issue>` when one exists).
- As short as possible; implementation details stay in the diff.

## Commit messages

A single line, short and concise: the change and the *why*, not a walkthrough of the code.

## Agents — binding workflow

Conventions are enforced by the project agents in `.claude/agents/`. **This is not optional tooling.**

- **`roadmap-builder` — invoke BEFORE any implementation planning** to turn a feature or issue into a **product roadmap of user stories** (Goal, shared principles, ordered `As a … I want … so that …` stories, Definition of done, Out of scope). No implementation detail. Roadmaps are written to the git-ignored `roadmaps/` directory (`roadmaps/<topic>-roadmap.md`). Skip for small or isolated changes.
- **`plan-builder` — invoke BEFORE drafting any plan** for a change that adds/changes a module, a provider, a user command / `<Plug>` mapping, the config schema, buffer rendering (extmarks/diagnostics), or async/HTTP code. Skip for typo fixes, renames, formatting, doc-only changes.
- **`code-reviewer` — invoke AFTER writing or modifying ANY Lua code**, before declaring the work done. Pass it the changed files. Resolve every issue it raises (or justify the exception).

### Choosing the model when invoking an agent

- **`roadmap-builder`** — default `opus`; `sonnet` for a small, well-understood feature.
- **`plan-builder`** — default `opus`; `sonnet` for a small, well-understood change.
- **`code-reviewer`** — default `sonnet`; escalate to `opus` when the diff touches **async/job control, HTTP/provider code, or secret handling**.

## Rules index

Focused conventions live in `.claude/rules/`. Files with `paths:` frontmatter load automatically when a matching file is read; the rest are always loaded.

- `workflow.md` — `make` targets, tooling, English-only, dependency policy.
- `plugin-structure.md` — directory layout, `plugin/` vs `lua/`, lazy `require`, optional `setup()`, `:Grammar` subcommands, `<Plug>` mappings, health check, Telescope extension.
- `module-layout.md` — `local M = {}`, require order, definition order, `return M`.
- `naming.md` — snake_case, no abbreviations, predicate naming, no `utils`/`helpers` modules.
- `control-flow.md` — no nested conditionals, early returns, extract local functions.
- `errors.md` — `value, err` returns, `pcall` only at boundaries, one `notify` module.
- `docs.md` — LuaCATS on the public API, comments only for non-obvious *why*, generated vimdoc.
- `async.md` — `vim.system`, `vim.schedule`, cancellation, never block the UI.
- `llm-providers.md` — provider adapter contract, normalized suggestion schema, prompt/response rules.
- `ui.md` — namespace, extmarks, diagnostics, highlight groups, stale ranges.
- `security.md` — API keys, buffer privacy, no shell interpolation.
- `tests.md` — busted + nlua, inline setup, whole-table assertions, no network.
