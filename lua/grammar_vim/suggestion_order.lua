local M = {}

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

---A copy of the suggestions ordered by start row, start column, then end column.
---@param suggestions grammar_vim.Suggestion[]
---@return grammar_vim.Suggestion[]
function M.sort(suggestions)
  local ordered = vim.list_slice(suggestions)
  table.sort(ordered, is_left_of)
  return ordered
end

return M
