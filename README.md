# grammar_vim

> A Grammarly-like writing assistant for Neovim, powered by the LLM of your choice.

![status: work in progress](https://img.shields.io/badge/status-WIP-orange)
![Neovim >= 0.11](https://img.shields.io/badge/Neovim-%3E%3D0.11-57A143?logo=neovim)
![license: MIT](https://img.shields.io/badge/license-MIT-blue)

> [!WARNING]
> **Work in progress.** Configuration, API key resolution, the health check and `:Grammar check` on the buffer or a selection, with all four adapters, categorized suggestions and their explanations, plus `:Grammar cancel`, `:Grammar clear` and a statusline status, are implemented. Everything else below describes the planned API, which may still change.

Press a key and grammar_vim sends the current buffer (or a selection) to an LLM (Claude, Gemini, OpenAI, or a local model). It underlines spelling, grammar, style and clarity issues in place. You can jump between them, read the explanation, and apply or dismiss each fix without leaving the editor.

## Features (planned)

- **Bring your own LLM**: Anthropic (Claude), Google (Gemini), OpenAI and Ollama (local), each with a configurable model and endpoint.
- **Inline marks**: suggestions are underlined in place and their lines are flagged in the sign column.
- **Categorized, explained suggestions**: each one fixes a single word, phrase or sentence and is labelled Correctness, Clarity, Engagement, Delivery or False friend / literal translation, with the fix and a one-line reason shown at the end of the line when the cursor is on it.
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
    { "<leader>gp", "<Plug>(GrammarVimPreview)", desc = "Grammar: preview suggestion" },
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

You don't have to call `setup()`. The plugin works with its defaults. You can configure it with `setup(opts)` (or lazy's `opts`), or by setting `vim.g.grammar_vim` before the plugin loads. Options are merged in that order: defaults, then `vim.g.grammar_vim`, then `setup(opts)`. Lists (`categories`, `filetypes`, `api_key_cmd`) replace the default instead of being merged.

An unknown option or a wrong type gives one error message, and the previous valid configuration (the defaults at first) stays in use. `:Grammar check` refuses to run until the configuration is fixed, so your text never goes to a provider you didn't choose. `:checkhealth grammar_vim` shows the same error.

```lua
require("grammar_vim").setup({
  provider = "anthropic",

  providers = {
    anthropic = {
      model = "claude-sonnet-5-5",
      base_url = "https://api.anthropic.com",
      api_key_env = "ANTHROPIC_API_KEY",
    },
    gemini = {
      model = "gemini-3.5-flash-lite",
      base_url = "https://generativelanguage.googleapis.com",
      api_key_env = "GEMINI_API_KEY",
    },
    openai = {
      model = "gpt-5-mini",
      base_url = "https://api.openai.com/v1",
      api_key_env = "OPENAI_API_KEY",
    },
    ollama = {
      model = "llama3.1",
      base_url = "http://localhost:11434",
      temperature = 0,
    },
    -- Any endpoint compatible with one of the built-in adapters
    groq = {
      adapter = "openai",
      model = "llama-3.3-70b-versatile",
      base_url = "https://api.groq.com/openai/v1",
      api_key_env = "GROQ_API_KEY",
    },
  },

  styles = {
    academic = "Academic writing for peer-reviewed papers: formal, precise, hedged claims.",
  },
  style = "natural",

  language = "en-US",
  categories = { "correctness", "clarity", "engagement", "delivery", "false_friend", "fluency" },
  filetypes = {},
  virtual_text = "cursor",
  preview = false,
  wrap = true,
  timeout = 30000,
  chunk_size = 6000,
})
```

| Option | Purpose | Default |
| --- | --- | --- |
| `provider` | Name of the active entry in `providers` | `"anthropic"` |
| `providers` | Settings for each provider, see below | `anthropic`, `gemini`, `openai`, `ollama` |
| `styles` | Named writing-style instructions (audience, formality, domain). Merged with the presets | `professional`, `natural`, `technical` |
| `style` | Name of the active entry in `styles` | `"natural"` |
| `language` | English variant suggestions should follow | `"en-US"` |
| `categories` | Suggestion categories to ask for and show: `correctness`, `clarity`, `engagement`, `delivery`, `false_friend`, `fluency` (correct but non-native phrasing, rewritten the way a native speaker would say it; may cover a whole sentence). Must not be empty | All |
| `filetypes` | Filetypes allowed to be checked (empty means any buffer) | `{}` |
| `virtual_text` | Where to show `Category: fix — explanation`: `"cursor"` for the suggestion under the cursor, `"always"` for every suggestion on each marked line, `false` for nowhere | `"cursor"` |
| `preview` | When the `:Grammar preview` float opens on its own: `"cursor"` when the cursor rests on a marked word in normal mode (after `'updatetime'` milliseconds), `false` for only on demand | `false` |
| `wrap` | Whether next/previous wraps around at the ends of the buffer | `true` |
| `timeout` | How long to wait for the provider, in milliseconds | `30000` |
| `chunk_size` | Most characters sent in one request. Longer text is split between paragraphs and sent one part at a time | `6000` |


### Providers

Each entry in `providers` accepts:

| Field | Purpose |
| --- | --- |
| `adapter` | Request format: `"anthropic"`, `"gemini"`, `"openai"` or `"ollama"`. Built-in entries default to their own name; your own entries must set it |
| `model` | Model name (letters, digits, `.`, `-`, `_`, `:` and `/`) |
| `base_url` | API endpoint. Must use `https://`; `http://` is allowed only for `localhost`, `127.0.0.1` and `[::1]` |
| `num_ctx` | Context window in tokens, sent to `ollama` only. Unset uses the server's default |
| `temperature` | Sampling temperature, 0 to 2; lower gives more repeatable results. Unset uses the provider's default. Defaults to `0` for `ollama`, which then always sends a temperature; unset elsewhere because some newer models (such as Claude Sonnet 5.5) reject non-default values |
| `api_version` | API version sent to the provider (letters, digits, `.`, `-`, `_`). Defaults to the adapter's version: `2023-06-01` for `anthropic`, `v1beta` for `gemini` |
| `api_key_env` | Environment variable holding the key, or `false` to turn off a built-in one |
| `api_key_cmd` | Command (a list of strings) whose output is the key |

Setting only some fields of a built-in entry keeps the others.

### API keys

API keys are **never** set as literal strings in your config. An `api_key` field is rejected. Use either:

- an environment variable: `api_key_env = "ANTHROPIC_API_KEY"` (the default for each cloud provider), or
- a command whose output is the key:

```lua
providers = {
  anthropic = {
    api_key_cmd = { "pass", "show", "api/anthropic" },
  },
}
```

- `api_key_cmd` wins over `api_key_env` when both are set.
- Only the first line of the command output is used, so `pass` entries with extra metadata lines work. Surrounding whitespace is trimmed; a key with spaces or control characters inside is rejected.
- The command must finish within 10 seconds.
- An entry with no key source needs no key, as with `ollama`. Set `api_key_env = false` to point a built-in entry at a local server that needs none.
- The key is never logged, shown in a message or saved.

## Usage

### Commands

| Command             | Description                                          |
| ------------------- | ---------------------------------------------------- |
| `:Grammar check`    | Check the buffer, or the selected lines              |
| `:Grammar next`     | Jump to the next suggestion                          |
| `:Grammar prev`     | Jump to the previous suggestion                      |
| `:Grammar preview`  | Preview the suggestion under the cursor in a float   |
| `:Grammar apply`    | Apply the suggestion under the cursor                |
| `:Grammar dismiss`  | Dismiss the suggestion under the cursor              |
| `:Grammar list`     | List all suggestions (Telescope or `vim.ui.select`)  |
| `:Grammar clear`    | Remove all suggestions from the buffer               |
| `:Grammar cancel`   | Cancel the running check                             |

`check`, `next`, `prev`, `preview`, `apply`, `dismiss`, `cancel` and `clear` are available so far; `list` is planned.

### Checking

`:Grammar check` sends the buffer to the active provider in the background, so you can keep editing. With a range (`:'<,'>Grammar check`, `:10,20Grammar check`, or `<Plug>(GrammarVimCheck)` in visual mode) only those lines are sent; a characterwise selection is widened to whole lines, and marks outside the range stay in place. When `filetypes` is not empty, a buffer whose filetype is not listed is refused and nothing is sent. When the reply arrives, each flagged span is underlined with its category's highlight and each affected line gets a `●` sign, coloured by the most important category on that line (correctness, clarity, engagement, delivery, false friend, then fluency). Each suggestion targets one word, phrase or sentence, never the whole text; a fluency rewrite may cover a whole sentence and overlap smaller suggestions inside it. With `virtual_text = "cursor"` (the default), resting the cursor on a marked word in normal mode shows `Category: fix — explanation` (`Category: (delete) — explanation` when the fix removes the text, or `Category: explanation` when there is no direct fix) at the end of the line; it hides when the cursor leaves the word, when you edit the word, or in insert mode. With `"always"`, every marked line shows this for all its suggestions, from left to right. The text is virtual text on the buffer, so another window showing the same buffer shows it too. Only the `categories` you enabled are asked for and shown. Running the check again stops a check still running on that buffer and replaces the previous marks. When nothing is flagged, you get a message saying the text looks clean.

A message names the provider when a check starts, and the [statusline](#statusline) can show its progress. Text longer than `chunk_size` characters is split between paragraphs and sent one part at a time; each part's marks appear as soon as its reply arrives, and a failure stops the parts still to come and is reported once. If you edit a flagged fragment while the check runs, its suggestion is dropped instead of being shown in the wrong place; adding or removing lines above a part that has not been checked yet drops that part's suggestions the same way. `:Grammar cancel` stops the running check and keeps the marks already shown. `:Grammar clear` stops it too and removes every mark from the buffer. Closing the buffer stops its check.

Every adapter asks the model for the same structured reply, so marks look the same whichever provider you use:

- `anthropic` and `gemini`: cloud APIs with a key.
- `openai`: OpenAI, or any endpoint compatible with its Chat Completions API and structured outputs (Groq, OpenRouter, LM Studio, llama.cpp server, Ollama's `/v1`). Without a key source, no `Authorization` header is sent.
- `ollama`: a local Ollama server. No key is needed unless it sits behind an authenticating proxy (then set `api_key_env` or `api_key_cmd`). Pull the model first (`ollama pull <model>`); if the server isn't running, the error asks whether `ollama serve` is up. Local models are slower, so raise `timeout` if checks time out. Ollama's default context window is small and it silently drops the start of longer prompts, so set `num_ctx` for long buffers, or lower `chunk_size`.

### Navigating

`:Grammar next` and `:Grammar prev` move the cursor to the start of the next or previous suggestion in buffer order, following each mark as you edit around it. Suggestions whose text you changed are skipped. With `wrap = true` (the default) they wrap around at the ends of the buffer; with `wrap = false` the cursor stays put and a message says there are no more suggestions. When the buffer has no suggestions left, a message says so instead of jumping.

### Previewing

`:Grammar preview` opens a small float below the cursor for the suggestion under it, showing its category, the original text (`Before`), the proposed text (`After`: the fix, `(delete)` when it removes the text, or `(no direct fix)`) and the reason. When several suggestions overlap there, each gets its own block, ordered by column. With `preview = "cursor"` it also opens on its own when the cursor rests on a marked word in normal mode; `'updatetime'` sets how long the cursor must rest. The float closes as soon as the cursor moves, insert mode starts or you leave the buffer. It uses your `'winborder'`, or a rounded border when that is empty. With no suggestion under the cursor, or only one whose text you changed, a message says so instead.

### Applying and dismissing

`:Grammar apply` replaces the text of the suggestion under the cursor with its fix as a single undo step, so `u` reverts it, and removes the mark. A fix that deletes text removes the fragment together with one adjacent space; when the fragment is a whole line, the line itself is removed. A suggestion with no direct fix cannot be applied, only dismissed. `:Grammar dismiss` removes the mark and leaves the text as it is. If you edited the flagged text since the check, applying is refused, the outdated mark is removed and the buffer is left untouched. When several suggestions overlap under the cursor, you choose one with `vim.ui.select`, which opens in Telescope if you use an extension such as [telescope-ui-select.nvim](https://github.com/nvim-telescope/telescope-ui-select.nvim). With no suggestion under the cursor, a message says so.

### Keymaps

No keymaps are set by default. Map the `<Plug>` mappings to whatever keys you like:

| `<Plug>` mapping           | Modes  | Suggested key |
| -------------------------- | ------ | ------------- |
| `<Plug>(GrammarVimCheck)`  | n, x   | `<leader>gc`  |
| `<Plug>(GrammarVimNext)`   | n      | `]g`          |
| `<Plug>(GrammarVimPrev)`   | n      | `[g`          |
| `<Plug>(GrammarVimPreview)`| n      | `<leader>gp`  |
| `<Plug>(GrammarVimApply)`  | n      | `<leader>ga`  |
| `<Plug>(GrammarVimDismiss)`| n      | `<leader>gd`  |
| `<Plug>(GrammarVimList)`   | n      | `<leader>gl`  |
| `<Plug>(GrammarVimCancel)` | n      | `<leader>gx`  |
| `<Plug>(GrammarVimClear)`  | n      | `<leader>gC`  |

```lua
vim.keymap.set({ "n", "x" }, "<leader>gc", "<Plug>(GrammarVimCheck)")
vim.keymap.set("n", "]g", "<Plug>(GrammarVimNext)")
vim.keymap.set("n", "[g", "<Plug>(GrammarVimPrev)")
vim.keymap.set("n", "<leader>gp", "<Plug>(GrammarVimPreview)")
vim.keymap.set("n", "<leader>ga", "<Plug>(GrammarVimApply)")
vim.keymap.set("n", "<leader>gd", "<Plug>(GrammarVimDismiss)")
vim.keymap.set("n", "<leader>gx", "<Plug>(GrammarVimCancel)")
vim.keymap.set("n", "<leader>gC", "<Plug>(GrammarVimClear)")
```

### Statusline

`require("grammar_vim").status()` returns the progress of the check running in the current buffer, such as `grammar: anthropic…` or `grammar: anthropic 2/5` for a text sent in parts, and an empty string when no check is running. Pass a buffer number to ask about another buffer. The plugin fires `User GrammarVimStatus` (with `data.bufnr`) whenever the status changes, so you can redraw:

```lua
vim.o.statusline = "%f %{v:lua.require'grammar_vim'.status()} %=%l:%c"
vim.api.nvim_create_autocmd("User", { pattern = "GrammarVimStatus", command = "redrawstatus" })
```

With lualine, add `function() return require("grammar_vim").status() end` to a section.

### Telescope

```vim
:Telescope grammar_vim
```

Load the extension yourself only if you need to call it from Lua before the first use:

```lua
require("telescope").load_extension("grammar_vim")
```

### Highlight groups

Every group is defined with `default = true`, so your colorscheme or your own `:highlight` definitions win. The virtual-text groups also colour the category label in the preview float.

| Category | Span group | Sign group | Virtual-text group | Default link (span / sign and text) |
| --- | --- | --- | --- | --- |
| Correctness | `GrammarVimCorrectness` | `GrammarVimSignCorrectness` | `GrammarVimVirtualTextCorrectness` | `SpellBad` / `ErrorMsg` (red) |
| Clarity | `GrammarVimClarity` | `GrammarVimSignClarity` | `GrammarVimVirtualTextClarity` | `SpellLocal` / `Directory` (blue) |
| Engagement | `GrammarVimEngagement` | `GrammarVimSignEngagement` | `GrammarVimVirtualTextEngagement` | `SpellLocal` / `Directory` (blue) |
| Delivery | `GrammarVimDelivery` | `GrammarVimSignDelivery` | `GrammarVimVirtualTextDelivery` | `SpellLocal` / `Directory` (blue) |
| False friend / literal translation | `GrammarVimFalseFriend` | `GrammarVimSignFalseFriend` | `GrammarVimVirtualTextFalseFriend` | `SpellCap` / `WarningMsg` (yellow) |
| Fluency (native-sounding rewrite) | `GrammarVimFluency` | `GrammarVimSignFluency` | `GrammarVimVirtualTextFluency` | `SpellLocal` / `Directory` (blue) |

The defaults link to spell and message groups, which colorschemes restyle in their own tones: red for errors, yellow for wrong terms, blue for improvements. The colour names are what most themes use.

### Health check

```vim
:checkhealth grammar_vim
```

Reports the Neovim version, whether `curl` is on `$PATH`, whether the configuration is valid, the active provider, whether its API key can be resolved, and whether Telescope is installed (a warning only). The key itself is never shown.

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
