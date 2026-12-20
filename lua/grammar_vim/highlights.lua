local category = require("grammar_vim.category")

local AUGROUP = "GrammarVim"

local SPAN_LINKS = {
  correctness = "DiagnosticUnderlineError",
  clarity = "DiagnosticUnderlineWarn",
  engagement = "DiagnosticUnderlineInfo",
  delivery = "DiagnosticUnderlineHint",
  false_friend = "SpellRare",
}

local SIGN_LINKS = {
  correctness = "DiagnosticSignError",
  clarity = "DiagnosticSignWarn",
  engagement = "DiagnosticSignInfo",
  delivery = "DiagnosticSignHint",
  false_friend = "Special",
}

local M = {}

local function set_links()
  for _, name in ipairs(category.names()) do
    vim.api.nvim_set_hl(0, category.highlight_group(name), { link = SPAN_LINKS[name], default = true })
    vim.api.nvim_set_hl(0, category.sign_highlight_group(name), { link = SIGN_LINKS[name], default = true })
  end
end

---Defines the highlight groups without overriding user or colorscheme definitions, and restores them after
---`:colorscheme` clears them. Safe to call repeatedly.
function M.define()
  set_links()
  local group = vim.api.nvim_create_augroup(AUGROUP, { clear = false })
  vim.api.nvim_clear_autocmds({ group = group, event = "ColorScheme" })
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_links })
end

return M
