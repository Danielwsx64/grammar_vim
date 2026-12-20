local category = require("grammar_vim.category")
local suggestion_order = require("grammar_vim.suggestion_order")
local untrusted_text = require("grammar_vim.untrusted_text")

local NO_FIX = "(no direct fix)"

---@class grammar_vim.PreviewHighlight
---@field row integer 0-based
---@field start_col integer 0-based byte column
---@field end_col integer 0-based byte column, exclusive
---@field group string

---@class grammar_vim.PreviewContent
---@field lines string[]
---@field highlights grammar_vim.PreviewHighlight[]

local M = {}

---@param suggestion grammar_vim.Suggestion
---@return string[]
local function block_lines(suggestion)
  local after = NO_FIX
  if suggestion.replacement then
    after = untrusted_text.plain(suggestion.replacement)
  end
  return {
    category.label(suggestion.category),
    "Before: " .. untrusted_text.plain(suggestion.original),
    "After:  " .. after,
    "Reason: " .. untrusted_text.plain(suggestion.message),
  }
end

---One block per suggestion, ordered by column and separated by a blank line: the category label, then the original
---text, the replacement and the explanation.
---@param suggestions grammar_vim.Suggestion[]
---@return grammar_vim.PreviewContent
function M.build(suggestions)
  local content = { lines = {}, highlights = {} }
  for index, suggestion in ipairs(suggestion_order.sort(suggestions)) do
    if index > 1 then
      table.insert(content.lines, "")
    end
    table.insert(content.highlights, {
      row = #content.lines,
      start_col = 0,
      end_col = #category.label(suggestion.category),
      group = category.virtual_text_highlight_group(suggestion.category),
    })
    vim.list_extend(content.lines, block_lines(suggestion))
  end
  return content
end

return M
