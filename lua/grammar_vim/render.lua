local category = require("grammar_vim.category")
local highlights = require("grammar_vim.highlights")

local NAMESPACE = vim.api.nvim_create_namespace("grammar_vim")

local SIGN_TEXT = "●"

local EXPLANATION_SEPARATOR = "  "

---@class grammar_vim.RowRange
---@field start_row integer 0-based
---@field end_row integer 0-based, exclusive; -1 for the end of the buffer

---@class grammar_vim.RenderOptions
---@field rows? grammar_vim.RowRange Rows whose marks are replaced; the whole buffer by default
---@field virtual_text? boolean Show each suggestion's category and explanation at the end of its line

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

---@param suggestions grammar_vim.Suggestion[]
---@return table<integer, grammar_vim.Suggestion[]>
local function group_by_row(suggestions)
  local by_row = {}
  for _, suggestion in ipairs(suggestions) do
    local row = suggestion.range.start_row
    by_row[row] = by_row[row] or {}
    table.insert(by_row[row], suggestion)
  end
  return by_row
end

---@param row_suggestions grammar_vim.Suggestion[]
---@return grammar_vim.Category
local function top_category(row_suggestions)
  local top = row_suggestions[1].category
  for _, suggestion in ipairs(row_suggestions) do
    if category.priority(suggestion.category) < category.priority(top) then
      top = suggestion.category
    end
  end
  return top
end

---@param suggestion_one grammar_vim.Suggestion
---@param suggestion_two grammar_vim.Suggestion
---@return boolean
local function is_left_of(suggestion_one, suggestion_two)
  if suggestion_one.range.start_col ~= suggestion_two.range.start_col then
    return suggestion_one.range.start_col < suggestion_two.range.start_col
  end
  return suggestion_one.range.end_col < suggestion_two.range.end_col
end

-- The message comes from the model; control characters would garble the end-of-line text.
---@param suggestion grammar_vim.Suggestion
---@return string[] chunk
local function explanation_chunk(suggestion)
  local message = suggestion.message:gsub("%c", " ")
  return {
    category.label(suggestion.category) .. ": " .. message,
    category.virtual_text_highlight_group(suggestion.category),
  }
end

---@param row_suggestions grammar_vim.Suggestion[]
---@return string[][]
local function explanation_chunks(row_suggestions)
  local ordered = vim.list_slice(row_suggestions)
  table.sort(ordered, is_left_of)
  local chunks = { explanation_chunk(ordered[1]) }
  for index = 2, #ordered do
    table.insert(chunks, { EXPLANATION_SEPARATOR })
    table.insert(chunks, explanation_chunk(ordered[index]))
  end
  return chunks
end

---@param bufnr integer
---@param row integer
---@param row_suggestions grammar_vim.Suggestion[]
---@param show_virtual_text boolean
local function mark_line(bufnr, row, row_suggestions, show_virtual_text)
  local extmark_opts = {
    sign_text = SIGN_TEXT,
    sign_hl_group = category.sign_highlight_group(top_category(row_suggestions)),
    strict = false,
  }
  if show_virtual_text then
    extmark_opts.virt_text = explanation_chunks(row_suggestions)
    extmark_opts.virt_text_pos = "eol"
  end
  vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, row, 0, extmark_opts)
end

---Replaces the marks in `opts.rows` (the whole buffer by default): one highlight per span, one sign per line using
---the line's highest-priority category, and optionally the line's explanations. Suggestions whose text no longer
---matches the buffer are skipped.
---@param bufnr integer
---@param suggestions grammar_vim.Suggestion[]
---@param opts grammar_vim.RenderOptions|nil
---@return integer shown
function M.show(bufnr, suggestions, opts)
  opts = opts or {}
  local rows = opts.rows or { start_row = 0, end_row = -1 }
  highlights.define()
  vim.api.nvim_buf_clear_namespace(bufnr, NAMESPACE, rows.start_row, rows.end_row)
  local shown = vim.tbl_filter(function(suggestion)
    return is_text_unchanged(bufnr, suggestion)
  end, suggestions)
  for _, suggestion in ipairs(shown) do
    mark_span(bufnr, suggestion)
  end
  for row, row_suggestions in pairs(group_by_row(shown)) do
    mark_line(bufnr, row, row_suggestions, opts.virtual_text == true)
  end
  return #shown
end

return M
