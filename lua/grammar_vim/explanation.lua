local category = require("grammar_vim.category")

local SUGGESTION_SEPARATOR = "  "
local FIX_SEPARATOR = " — "

local M = {}

-- Model output is untrusted: control characters would garble the end-of-line text.
---@param text string
---@return string
local function sanitize(text)
  return (text:gsub("%c", " "))
end

---@param suggestion_one grammar_vim.Suggestion
---@param suggestion_two grammar_vim.Suggestion
---@return boolean
local function is_left_of(suggestion_one, suggestion_two)
  if suggestion_one.range.start_row ~= suggestion_two.range.start_row then
    return suggestion_one.range.start_row < suggestion_two.range.start_row
  end
  if suggestion_one.range.start_col ~= suggestion_two.range.start_col then
    return suggestion_one.range.start_col < suggestion_two.range.start_col
  end
  return suggestion_one.range.end_col < suggestion_two.range.end_col
end

---@param suggestion grammar_vim.Suggestion
---@return string
local function describe(suggestion)
  local text = sanitize(suggestion.message)
  if suggestion.replacement then
    text = sanitize(suggestion.replacement) .. FIX_SEPARATOR .. text
  end
  return category.label(suggestion.category) .. ": " .. text
end

---`Category: fix — explanation` per suggestion, ordered by column, as virtual-text chunks.
---@param suggestions grammar_vim.Suggestion[]
---@return string[][]
function M.chunks(suggestions)
  local ordered = vim.list_slice(suggestions)
  table.sort(ordered, is_left_of)
  local chunks = {}
  for index, suggestion in ipairs(ordered) do
    if index > 1 then
      table.insert(chunks, { SUGGESTION_SEPARATOR })
    end
    table.insert(chunks, { describe(suggestion), category.virtual_text_highlight_group(suggestion.category) })
  end
  return chunks
end

return M
