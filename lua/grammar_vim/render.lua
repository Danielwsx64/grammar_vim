local category = require("grammar_vim.category")
local highlights = require("grammar_vim.highlights")

local NAMESPACE = vim.api.nvim_create_namespace("grammar_vim")

local SIGN_TEXT = "●"

---@class grammar_vim.RowRange
---@field start_row integer 0-based
---@field end_row integer 0-based, exclusive; -1 for the end of the buffer

local M = {}

M.NAMESPACE = NAMESPACE

---@param bufnr integer
---@param suggestion grammar_vim.Suggestion
---@return boolean
local function is_text_unchanged(bufnr, suggestion)
  local range = suggestion.range
  local line = vim.api.nvim_buf_get_lines(bufnr, range.start_row, range.start_row + 1, false)[1] or ""
  return line:sub(range.start_col + 1, range.end_col) == suggestion.original
end

---@param bufnr integer
---@param suggestion grammar_vim.Suggestion
local function mark_span(bufnr, suggestion)
  local range = suggestion.range
  vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, range.start_row, range.start_col, {
    end_row = range.end_row,
    end_col = range.end_col,
    hl_group = category.highlight_group(suggestion.category),
    strict = false,
  })
end

---@param bufnr integer
---@param row integer
---@param name grammar_vim.Category
local function mark_line(bufnr, row, name)
  vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, row, 0, {
    sign_text = SIGN_TEXT,
    sign_hl_group = category.sign_highlight_group(name),
    strict = false,
  })
end

---@param top_categories table<integer, grammar_vim.Category>
---@param suggestion grammar_vim.Suggestion
local function keep_top_category(top_categories, suggestion)
  local row = suggestion.range.start_row
  local current = top_categories[row]
  if current and category.priority(current) <= category.priority(suggestion.category) then
    return
  end
  top_categories[row] = suggestion.category
end

---Replaces the marks in `rows` (the whole buffer by default): one highlight per span, one sign per line using the
---line's highest-priority category. Suggestions whose text no longer matches the buffer are skipped.
---@param bufnr integer
---@param suggestions grammar_vim.Suggestion[]
---@param rows grammar_vim.RowRange|nil
---@return integer shown
function M.show(bufnr, suggestions, rows)
  rows = rows or { start_row = 0, end_row = -1 }
  highlights.define()
  vim.api.nvim_buf_clear_namespace(bufnr, NAMESPACE, rows.start_row, rows.end_row)
  local shown = vim.tbl_filter(function(suggestion)
    return is_text_unchanged(bufnr, suggestion)
  end, suggestions)
  local top_categories = {}
  for _, suggestion in ipairs(shown) do
    mark_span(bufnr, suggestion)
    keep_top_category(top_categories, suggestion)
  end
  for row, name in pairs(top_categories) do
    mark_line(bufnr, row, name)
  end
  return #shown
end

return M
