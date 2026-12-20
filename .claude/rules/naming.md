# Rules: Naming

- Functions, variables, fields, files: `snake_case`. Constants: `UPPER_SNAKE_CASE`. Types: `grammar_vim.PascalCase` (`grammar_vim.Suggestion`).
- Predicates start with `is_` / `has_` / `can_` and return a strict boolean: `is_stale(suggestion)`.
- Functions returning `nil, err` on failure are named for the value (`resolve_api_key`); callers check the second return.
- **No abbreviated names.** `buf` → `bufnr` (Neovim convention for buffer numbers is the one accepted short form, along with `winid`, `ns_id`, `opts`), never `sug`, `cfg`, `msg`, `res`, `tmp`, `s1`. Single letters only as loop indices over a numeric range (`for i = 1, n`).
- Enumerated bindings use word-numbers: `suggestion_one`, `suggestion_two` — never `s1`, `sugg_a`.
- **Flag vague names** — `data`, `result`, `stuff`, `handle`, `process`, `do_thing`, `info`. Name by what it is.
- **No `utils`, `helpers`, `common`, `misc` modules.** Name by purpose: `grammar_vim.text_range`, `grammar_vim.notify`.
- Highlight groups: `GrammarVim<Category>` (`GrammarVimCorrectness`, `GrammarVimSignClarity`). Augroups: `GrammarVim`. Namespaces: `grammar_vim`. `<Plug>` maps: `<Plug>(GrammarVim<Action>)`.
- Unused parameters are prefixed with `_` (`function(_err, output)`).
