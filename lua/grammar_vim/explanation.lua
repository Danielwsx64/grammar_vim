local category = require("grammar_vim.category")
local suggestion_order = require("grammar_vim.suggestion_order")
local untrusted_text = require("grammar_vim.untrusted_text")

local SUGGESTION_SEPARATOR = "  "
local FIX_SEPARATOR = " — "

---@type table<grammar_vim.FixKind, fun(suggestion: grammar_vim.Suggestion): string|nil>
local FIX_TEXT = {
  replace = function(suggestion)
    return untrusted_text.plain(suggestion.replacement or "")
  end,
  delete = function()
    return "(delete)"
  end,
  none = function()
    return nil
  end,
}

local M = {}

---`Category: fix — explanation`, or `Category: explanation` when there is no direct fix.
---@param suggestion grammar_vim.Suggestion
---@return string
function M.describe(suggestion)
  local text = untrusted_text.plain(suggestion.message)
  local fix_text = FIX_TEXT[suggestion.fix](suggestion)
  if fix_text then
    text = fix_text .. FIX_SEPARATOR .. text
  end
  return category.label(suggestion.category) .. ": " .. text
end

---`Category: fix — explanation` per suggestion, ordered by column, as virtual-text chunks.
---@param suggestions grammar_vim.Suggestion[]
---@return string[][]
function M.chunks(suggestions)
  local chunks = {}
  for index, suggestion in ipairs(suggestion_order.sort(suggestions)) do
    if index > 1 then
      table.insert(chunks, { SUGGESTION_SEPARATOR })
    end
    table.insert(chunks, { M.describe(suggestion), category.virtual_text_highlight_group(suggestion.category) })
  end
  return chunks
end

return M
