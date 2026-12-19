# Rules: Workflow & Tooling

- After finishing any change, run `make check` (`fmt-check`, `lint`, `typecheck`, `test`). Resolve every issue before declaring work done.
  - `make fmt` — StyLua (`.stylua.toml` is authoritative; never hand-format against it).
  - `make lint` — selene (`selene.toml`). Fix the code; add a `-- selene: allow(<lint>)` only with a *why*.
  - `make typecheck` — lua-language-server `--check` with `.luarc.json`. New warnings are errors.
  - `make test` — busted via nlua (`luarocks test --local`). Single file: `make test SPEC=spec/grammar_vim/foo_spec.lua`.
- Lua 5.1 and StyLua are pinned in `.tool-versions` (asdf). selene and lua-language-server come from Mason; the Makefile appends Mason's `bin/` to `PATH`.
- All code, comments, annotations, spec descriptions, and commit/PR messages are in **English. No exceptions.**
- **Minimum Neovim is 0.11.** Don't use APIs newer than that without a `vim.fn.has("nvim-0.12")` guard; don't use deprecated ones (`vim.loop` → `vim.uv`, `nvim_buf_set_option` → `vim.bo[buf]`, `vim.lsp.util.*` internals).
- **No new runtime dependencies.** HTTP is `curl` through `vim.system`. Telescope (and any other plugin) is optional: `pcall(require, "telescope")` and degrade gracefully.
- Test-only dependencies go in the rockspec `test_dependencies`, never in `dependencies`.
- **Never hand-edit `doc/grammar_vim.txt`** — it is generated from `README.md` by panvimdoc (`make docs` / CI). User-visible changes update `README.md`.
- Don't leave debug artifacts: `print`, `vim.print`, `P(...)`, `dbg` outside spec files.
