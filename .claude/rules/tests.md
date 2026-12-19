---
paths:
  - "spec/**"
---
# Rules: Tests (busted + nlua)

Code and its specs ship **together** in the same change — never defer tests.

## Setup

- Specs live in `spec/`, mirroring `lua/`: `lua/grammar_vim/render.lua` → `spec/grammar_vim/render_spec.lua`. Busted runs inside Neovim via **nlua** (`.busted`), so the full `vim.*` API is available.
- **Every module gets a matching spec file.** Every public function is exercised across its success and main failure paths.
- **Inline setup in each `it`.** No shared mini-DSL helpers in spec files, no upvalues mutated across tests. `before_each` only for resetting global plugin state (`package.loaded`, config reset) — never for building the fixture under test.
- **Real buffers over mocks.** Create a scratch buffer (`vim.api.nvim_create_buf(false, true)` + `nvim_buf_set_lines`) per test and delete it at the end of the `it`.
- **No network, ever.** Providers are tested with fixture JSON through their pure `build_request` / `parse_response`. The HTTP layer is tested by stubbing the transport (`vim.system`) only — never stub internal `grammar_vim.*` modules except as a documented last resort.
- Async code: drive it with `vim.wait(timeout_ms, condition)` — never `os.execute("sleep")` or busy loops. Keep the timeout explicit in each call.

## Naming

- `describe("grammar_vim.render")` per module, nested `describe("render()")` per public function.
- `it` labels are short behavior scenarios: `it("drops suggestions whose text changed")`. No return-value narration, no module paths.
- Same naming rules as library code: no abbreviations, word-numbers for enumerations (`suggestion_one`).

## Assertions

- Every `it` asserts at least once.
- **Compare whole values with `assert.same`** (deep equality) — never assert a handful of fields when the full table is known. `assert.are.equal` only for primitives.
- For extmarks/text, read back from the buffer (`nvim_buf_get_lines`, `nvim_buf_get_extmarks(..., { details = true })`) and compare the full result.
- Failure paths assert the full return: `assert.same({ nil, "buffer is gone" }, { apply(bufnr, suggestion) })`.
- No `pending` / skipped specs committed without a linked issue.
