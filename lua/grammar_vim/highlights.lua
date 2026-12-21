local category = require("grammar_vim.category")

local AUGROUP = "GrammarVim"

-- Spell and message groups, not Diagnostic*: colorschemes reliably restyle these, while many leave Diagnostic* at
-- Neovim's pure red/orange. Red flags errors, yellow wrong terms, blue improvements.
local SPAN_LINKS = {
  correctness = "SpellBad",
  clarity = "SpellLocal",
  engagement = "SpellLocal",
  delivery = "SpellLocal",
  false_friend = "SpellCap",
  fluency = "SpellLocal",
}

local TEXT_LINKS = {
  correctness = "ErrorMsg",
  clarity = "Directory",
  engagement = "Directory",
  delivery = "Directory",
  false_friend = "WarningMsg",
  fluency = "Directory",
}

local M = {}

local function set_links()
  for _, name in ipairs(category.names()) do
    vim.api.nvim_set_hl(0, category.highlight_group(name), { link = SPAN_LINKS[name], default = true })
    vim.api.nvim_set_hl(0, category.sign_highlight_group(name), { link = TEXT_LINKS[name], default = true })
    vim.api.nvim_set_hl(0, category.virtual_text_highlight_group(name), { link = TEXT_LINKS[name], default = true })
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
