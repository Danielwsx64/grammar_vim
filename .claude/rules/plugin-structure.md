# Rules: Plugin Structure

Based on Neovim's `:h lua-plugin` and [nvim-best-practices](https://github.com/lumen-oss/nvim-best-practices).

## Layout

    plugin/grammar_vim.lua                    -- guards + :Grammar command + <Plug> maps. Nothing heavy.
    lua/grammar_vim.lua                       -- public API (setup + entry points). Thin; delegates.
    lua/grammar_vim/<domain>.lua              -- one domain per module (config, render, navigate, …)
    lua/grammar_vim/providers/<name>.lua      -- one LLM adapter per file
    lua/grammar_vim/health.lua                -- :checkhealth grammar_vim
    lua/telescope/_extensions/grammar_vim.lua -- optional Telescope picker
    spec/grammar_vim/<domain>_spec.lua        -- mirrors lua/grammar_vim/

## Startup cost

- `plugin/grammar_vim.lua` **must not** `require` any `grammar_vim.*` module at top level. Requires happen inside command/mapping callbacks so startup stays ~0 ms.
- No autocommands created at startup unless they are cheap and namespaced in an augroup `GrammarVim` (`clear = true`).

## Configuration

- **`setup()` is optional.** The plugin works with defaults when the user never calls it. Config sources, merged in order: defaults → `vim.g.grammar_vim` → `setup(opts)`.
- Config lives in `grammar_vim.config`; it is merged with `vim.tbl_deep_extend("force", ...)` and **validated** with `vim.validate` — unknown keys and wrong types produce one clear `notify` error, not a stack trace.
- The config schema is described with a `---@class grammar_vim.Config` (all fields optional for users) and `grammar_vim.InternalConfig` (resolved, all fields present).
- No global state outside the config module and a per-buffer state module.

## Commands

- **One** user command: `:Grammar <subcommand> [args]`, implemented as a subcommand table `{ impl = fn, complete = fn? }` with `complete` for subcommand names. Never one top-level command per action (`:GrammarNext`, `:GrammarApply`, …).
- Unknown subcommand → `notify` error listing valid ones.
- Commands that act on a range accept `range = true` and use `opts.line1`/`opts.line2`.

## Keymaps

- **No default keymaps.** Expose `<Plug>(GrammarVimCheck)`, `<Plug>(GrammarVimNext)`, … with a `desc`, and document suggested binds in the README.
- Buffer-local maps only for plugin-owned buffers (floating previews), with `{ buffer = buf, nowait = true }`.

## Health & integrations

- `health.lua` checks: Neovim version, `curl` on `$PATH`, provider configured, API key *resolvable* (never print it), optional Telescope presence.
- Optional integrations are probed with `pcall(require, ...)`; a missing one is a `vim.health.warn`, never an error.
- Filetype-agnostic by default; filetype filtering is a user option.
