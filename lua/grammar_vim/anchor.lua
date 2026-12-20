---@class grammar_vim.Range
---@field start_row integer 0-based
---@field start_col integer 0-based byte column
---@field end_row integer
---@field end_col integer Exclusive

---@class grammar_vim.Suggestion
---@field id string Stable within one check run
---@field category grammar_vim.Category
---@field range grammar_vim.Range
---@field original string Exact text the range covered when checked
---@field fix grammar_vim.FixKind
---@field replacement string|nil Set only when `fix` is `"replace"`
---@field message string

local M = {}

---@param range_one grammar_vim.Range
---@param range_two grammar_vim.Range
---@return boolean
local function is_before(range_one, range_two)
  if range_one.start_row ~= range_two.start_row then
    return range_one.start_row < range_two.start_row
  end
  if range_one.start_col ~= range_two.start_col then
    return range_one.start_col < range_two.start_col
  end
  return range_one.end_col < range_two.end_col
end

---@param finding grammar_vim.Finding
---@param row integer
---@param start_col integer
---@return grammar_vim.Suggestion
local function to_suggestion(finding, row, start_col)
  ---@type string|nil
  local replacement
  if finding.fix == "replace" then
    replacement = finding.replacement
  end
  return {
    id = "",
    category = finding.category,
    range = { start_row = row, start_col = start_col, end_row = row, end_col = start_col + #finding.original },
    original = finding.original,
    fix = finding.fix,
    replacement = replacement,
    message = finding.message,
  }
end

---Locates each finding's text on its line and computes byte ranges; the model's own positions are never trusted.
---Repeated fragments on one line take successive occurrences. Findings that cannot be located are dropped.
---@param findings grammar_vim.Finding[]
---@param lines string[] The exact lines that were sent
---@param first_row integer 0-based buffer row of `lines[1]`
---@return grammar_vim.Suggestion[] suggestions Sorted by position
function M.locate(findings, lines, first_row)
  local next_search_col = {}
  local suggestions = {}
  for _, finding in ipairs(findings) do
    local line = lines[finding.line] or ""
    local search_key = finding.line .. "\0" .. finding.original
    local start_index = line:find(finding.original, next_search_col[search_key] or 1, true)
    if start_index then
      next_search_col[search_key] = start_index + #finding.original
      table.insert(suggestions, to_suggestion(finding, first_row + finding.line - 1, start_index - 1))
    end
  end
  table.sort(suggestions, function(suggestion_one, suggestion_two)
    return is_before(suggestion_one.range, suggestion_two.range)
  end)
  for index, suggestion in ipairs(suggestions) do
    suggestion.id = tostring(index)
  end
  return suggestions
end

return M
