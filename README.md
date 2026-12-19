# grammar_vim

> A Grammarly-like writing assistant for Neovim, powered by the LLM of your choice.

![status: work in progress](https://img.shields.io/badge/status-WIP-orange)
![Neovim >= 0.11](https://img.shields.io/badge/Neovim-%3E%3D0.11-57A143?logo=neovim)
![license: MIT](https://img.shields.io/badge/license-MIT-blue)

> [!WARNING]
> **Work in progress.** Nothing below is implemented yet. This README describes the planned API, which may still change.

Press a key and grammar_vim sends the current buffer (or a selection) to an LLM (Claude, Gemini, OpenAI, or a local model). It underlines spelling, grammar, style and clarity issues in place. You can jump between them, read the explanation, and apply or dismiss each fix without leaving the editor.

## Features (planned)

- **Bring your own LLM**: Anthropic (Claude), Google (Gemini), OpenAI and Ollama (local), each with a configurable model and endpoint.
- **Inline marks**: suggestions are underlined in place (or shown as `vim.diagnostic` entries if you prefer).
- **Fast navigation**: jump to the next/previous suggestion, preview the explanation in a float.
- **Apply or dismiss**: one keystroke per fix, one undo step per fix.
- **Picker**: list all suggestions with Telescope, or with `vim.ui.select` when Telescope isn't installed.
- **Never blocks**: requests run asynchronously and are cancelled when you re-check or close the buffer.
- **Private by default**: API keys are read from env vars or a command (e.g. your password manager). Buffer text is sent only to the provider you chose and is never logged.
- **Zero dependencies**: only `curl` is required. Telescope is optional.

## Requirements

- Neovim **>= 0.11**
- `curl` on `$PATH`
- An API key for your provider (not needed for Ollama)
- _Optional:_ [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim)

## Installation

### [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "Danielwsx64/grammar_vim",
  cmd = "Grammar",
  keys = {
    { "<leader>gc", "<Plug>(GrammarVimCheck)", mode = { "n", "x" }, desc = "Grammar: check" },
    { "]g", "<Plug>(GrammarVimNext)", desc = "Grammar: next suggestion" },
    { "[g", "<Plug>(GrammarVimPrev)", desc = "Grammar: previous suggestion" },
    { "<leader>ga", "<Plug>(GrammarVimApply)", desc = "Grammar: apply suggestion" },
    { "<leader>gd", "<Plug>(GrammarVimDismiss)", desc = "Grammar: dismiss suggestion" },
    { "<leader>gl", "<Plug>(GrammarVimList)", desc = "Grammar: list suggestions" },
  },
  opts = {
    provider = "anthropic",
  },
}
```

### [rocks.nvim](https://github.com/nvim-neorocks/rocks.nvim)

```vim
:Rocks install grammar_vim
```

## Configuration

You don't have to call `setup()`. The plugin works with its defaults. You can configure it with `setup(opts)` (or lazy's `opts`), or by setting `vim.g.grammar_vim` before the plugin loads.

```lua
require("grammar_vim").setup({
  -- "anthropic" | "gemini" | "openai" | "ollama"
  provider = "anthropic",

  providers = {
    anthropic = {
      model = "claude-sonnet-5-5",
      api_key_env = "ANTHROPIC_API_KEY",
    },
    gemini = {
      model = "gemini-2.5-flash",
      api_key_env = "GEMINI_API_KEY",
    },
    openai = {
      model = "gpt-5-mini",
      api_key_env = "OPENAI_API_KEY",
    },
    ollama = {
      model = "llama3.1",
      base_url = "http://localhost:11434",
    },
  },

  -- Language and style instructions sent to the model
  language = "en-US",
  style = "Clear and concise technical writing",

  -- Which kinds of suggestions to show
  kinds = { "spelling", "grammar", "style", "clarity", "tone" },

  -- "extmarks" (underline in place) | "diagnostics" (vim.diagnostic)
  render = "extmarks",

  -- Wrap around when navigating past the last/first suggestion
  wrap = true,

  -- Request timeout in milliseconds
  timeout = 30000,
})
```

### API keys

API keys are **never** set as literal strings in your config. Use either:

- an environment variable: `api_key_env = "ANTHROPIC_API_KEY"` (the default for each provider), or
- a command whose stdout is the key:

```lua
providers = {
  anthropic = {
    api_key_cmd = { "pass", "show", "api/anthropic" },
  },
}
```

## Usage

### Commands

| Command             | Description                                          |
| ------------------- | ---------------------------------------------------- |
| `:Grammar check`    | Check the buffer, or the selected range              |
| `:Grammar next`     | Jump to the next suggestion                          |
| `:Grammar prev`     | Jump to the previous suggestion                      |
| `:Grammar apply`    | Apply the suggestion under the cursor                |
| `:Grammar dismiss`  | Dismiss the suggestion under the cursor              |
| `:Grammar list`     | List all suggestions (Telescope or `vim.ui.select`)  |
| `:Grammar clear`    | Remove all suggestions from the buffer               |
| `:Grammar cancel`   | Cancel the running check                             |

### Keymaps

No keymaps are set by default. Map the `<Plug>` mappings to whatever keys you like:

| `<Plug>` mapping           | Modes  | Suggested key |
| -------------------------- | ------ | ------------- |
| `<Plug>(GrammarVimCheck)`  | n, x   | `<leader>gc`  |
| `<Plug>(GrammarVimNext)`   | n      | `]g`          |
| `<Plug>(GrammarVimPrev)`   | n      | `[g`          |
| `<Plug>(GrammarVimApply)`  | n      | `<leader>ga`  |
| `<Plug>(GrammarVimDismiss)`| n      | `<leader>gd`  |
| `<Plug>(GrammarVimList)`   | n      | `<leader>gl`  |

```lua
vim.keymap.set({ "n", "x" }, "<leader>gc", "<Plug>(GrammarVimCheck)")
vim.keymap.set("n", "]g", "<Plug>(GrammarVimNext)")
vim.keymap.set("n", "[g", "<Plug>(GrammarVimPrev)")
```

### Telescope

```vim
:Telescope grammar_vim
```

Load the extension yourself only if you need to call it from Lua before the first use:

```lua
require("telescope").load_extension("grammar_vim")
```

### Highlight groups

| Group                    | Default link               |
| ------------------------ | -------------------------- |
| `GrammarVimError`        | `DiagnosticUnderlineError` |
| `GrammarVimWarning`      | `DiagnosticUnderlineWarn`  |
| `GrammarVimSuggestion`   | `DiagnosticUnderlineHint`  |

### Health check

```vim
:checkhealth grammar_vim
```

## Privacy

The plugin sends the text you check, and only that text, to the provider you configured. It does not send other buffers, file paths or environment details. API keys and buffer contents are never logged. Use the `ollama` provider to keep everything on your machine.

## Development

Requirements: Lua 5.1 + [luarocks](https://luarocks.org), [StyLua](https://github.com/JohnnyMorganz/StyLua), [selene](https://github.com/Kampfkarren/selene), [lua-language-server](https://github.com/LuaLS/lua-language-server).

Lua and StyLua are pinned in `.tool-versions` ([asdf](https://asdf-vm.com)). selene and lua-language-server come from [mason.nvim](https://github.com/mason-org/mason.nvim). `make` also finds binaries in Mason's `bin/` directory.

```sh
asdf plugin add lua      # bundles luarocks
asdf plugin add stylua
asdf install
# then inside Neovim: :MasonInstall selene lua-language-server
```

```sh
make deps       # install busted + nlua into ~/.luarocks
make fmt        # format with StyLua
make lint       # selene
make typecheck  # lua-language-server --check
make test       # busted (inside Neovim via nlua)
make check      # all of the above — run before every PR
```

Tests live in `spec/` and mirror `lua/`. `doc/grammar_vim.txt` is generated from this README by [panvimdoc](https://github.com/kdheepak/panvimdoc), so don't edit it by hand.

## License

[MIT](./LICENSE)
