local category = require("grammar_vim.category")
local explanation = require("grammar_vim.explanation")
local highlights = require("grammar_vim.highlights")
local state = require("grammar_vim.state")

local NAMESPACE = vim.api.nvim_create_namespace("grammar_vim")

local AUGROUP = "GrammarVim"

local SIGN_TEXT = "●"

-- Unloading frees the buffer's extmarks, so remembered extmark ids would point at nothing or at reused ids.
local UNLOAD_EVENTS = { "BufUnload", "BufWipeout" }

---@class grammar_vim.RowRange
---@field start_row integer 0-based
---@field end_row integer 0-based, exclusive; -1 for the end of the buffer

---@class grammar_vim.Mark
---@field extmark_id integer
---@field suggestion grammar_vim.Suggestion With `range` read from the extmark

---@class grammar_vim.AddOptions
---@field virtual_text? grammar_vim.VirtualTextMode Only `"always"` adds explanations to the line marks

---@class grammar_vim.RenderOptions: grammar_vim.AddOptions
---@field rows? grammar_vim.RowRange Rows whose marks are replaced; the whole buffer by default

local M = {}

M.NAMESPACE = NAMESPACE
M.AUGROUP = AUGROUP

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
---@return integer extmark_id
local function mark_span(bufnr, suggestion)
  local range = suggestion.range
  return vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, range.start_row, range.start_col, {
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

---@param bufnr integer
---@param row integer
---@param row_suggestions grammar_vim.Suggestion[]
---@param show_explanations boolean
local function mark_line(bufnr, row, row_suggestions, show_explanations)
  local extmark_opts = {
    sign_text = SIGN_TEXT,
    sign_hl_group = category.sign_highlight_group(top_category(row_suggestions)),
    strict = false,
  }
  if show_explanations then
    extmark_opts.virt_text = explanation.chunks(row_suggestions)
    extmark_opts.virt_text_pos = "eol"
  end
  vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, row, 0, extmark_opts)
end

---@param bufnr integer
---@param extmark_id integer
local function forget_if_cleared(bufnr, extmark_id)
  if #vim.api.nvim_buf_get_extmark_by_id(bufnr, NAMESPACE, extmark_id, {}) == 0 then
    state.forget_extmark(bufnr, extmark_id)
  end
end

---@param mark vim.api.keyset.get_extmark_item
---@return boolean
local function is_explained_line_mark(mark)
  local details = mark[4] or {}
  return details.sign_text ~= nil and details.virt_text ~= nil
end

-- Lines outside a range check keep the marks of an earlier `"always"` render; strip their explanations so they do
-- not duplicate the cursor hint.
---@param bufnr integer
local function drop_line_explanations(bufnr)
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, NAMESPACE, 0, -1, { details = true })
  vim.iter(marks):filter(is_explained_line_mark):each(function(mark)
    vim.api.nvim_buf_set_extmark(bufnr, NAMESPACE, mark[2], mark[3], {
      id = mark[1],
      sign_text = mark[4].sign_text,
      sign_hl_group = mark[4].sign_hl_group,
      strict = false,
    })
  end)
end

---@param row_one integer
---@param col_one integer
---@param row_two integer
---@param col_two integer
---@return boolean
local function is_before_position(row_one, col_one, row_two, col_two)
  return row_one < row_two or (row_one == row_two and col_one < col_two)
end

---@param mark vim.api.keyset.get_extmark_item
---@param row integer
---@param col integer
---@return boolean
local function is_covering(mark, row, col)
  local details = mark[4] or {}
  return not is_before_position(row, col, mark[2], mark[3])
    and is_before_position(row, col, details.end_row or mark[2], details.end_col or mark[3])
end

---@param bufnr integer
---@param mark vim.api.keyset.get_extmark_item
---@return grammar_vim.Suggestion|nil
local function with_current_range(bufnr, mark)
  local suggestion = state.suggestion_for(bufnr, mark[1])
  if not suggestion then
    return nil
  end
  local details = mark[4] or {}
  local current = vim.deepcopy(suggestion)
  current.range = { start_row = mark[2], start_col = mark[3], end_row = details.end_row, end_col = details.end_col }
  return current
end

---@param bufnr integer
---@param mark vim.api.keyset.get_extmark_item
---@return grammar_vim.Mark|nil
local function to_mark(bufnr, mark)
  local suggestion = with_current_range(bufnr, mark)
  if not suggestion then
    return nil
  end
  return { extmark_id = mark[1], suggestion = suggestion }
end

---@param mark vim.api.keyset.get_extmark_item
---@return boolean
local function is_line_mark(mark)
  return (mark[4] or {}).sign_text ~= nil
end

---@param mark vim.api.keyset.get_extmark_item
---@return boolean
local function has_explanation(mark)
  return (mark[4] or {}).virt_text ~= nil
end

-- The sign shows the row's highest-priority category, so it is rebuilt from the spans that remain.
---@param bufnr integer
---@param row integer
local function refresh_line_mark(bufnr, row)
  local row_marks = vim.api.nvim_buf_get_extmarks(bufnr, NAMESPACE, { row, 0 }, { row, -1 }, { details = true })
  local line_marks = vim.tbl_filter(is_line_mark, row_marks)
  local show_explanations = vim.iter(line_marks):any(has_explanation)
  for _, mark in ipairs(line_marks) do
    vim.api.nvim_buf_del_extmark(bufnr, NAMESPACE, mark[1])
  end
  local remaining = vim
    .iter(row_marks)
    :map(function(mark)
      return with_current_range(bufnr, mark)
    end)
    :totable()
  if #remaining == 0 then
    return
  end
  mark_line(bufnr, row, remaining, show_explanations)
end

---Drops everything known about the buffer, and stops its running check, once it is unloaded or wiped. Safe to call
---repeatedly.
---@param bufnr integer
function M.forget_on_unload(bufnr)
  local group = vim.api.nvim_create_augroup(AUGROUP, { clear = false })
  vim.api.nvim_clear_autocmds({ group = group, buffer = bufnr, event = UNLOAD_EVENTS })
  vim.api.nvim_create_autocmd(UNLOAD_EVENTS, {
    group = group,
    buffer = bufnr,
    callback = function()
      state.forget(bufnr)
    end,
  })
end

---Removes the marks in `rows` (the whole buffer by default) and forgets their suggestions.
---@param bufnr integer
---@param rows grammar_vim.RowRange|nil
function M.clear(bufnr, rows)
  rows = rows or { start_row = 0, end_row = -1 }
  vim.api.nvim_buf_clear_namespace(bufnr, NAMESPACE, rows.start_row, rows.end_row)
  for _, extmark_id in ipairs(state.extmark_ids(bufnr)) do
    forget_if_cleared(bufnr, extmark_id)
  end
end

---Adds marks without removing any: one highlight per span, one sign per line using the line's highest-priority
---category, and with `virtual_text = "always"` the line's explanations. Suggestions whose text no longer matches the
---buffer are skipped.
---@param bufnr integer
---@param suggestions grammar_vim.Suggestion[]
---@param opts grammar_vim.AddOptions|nil
---@return integer shown
function M.add(bufnr, suggestions, opts)
  opts = opts or {}
  highlights.define()
  M.forget_on_unload(bufnr)
  if opts.virtual_text ~= "always" then
    drop_line_explanations(bufnr)
  end
  local shown = vim.tbl_filter(function(suggestion)
    return is_text_unchanged(bufnr, suggestion)
  end, suggestions)
  for _, suggestion in ipairs(shown) do
    state.remember(bufnr, mark_span(bufnr, suggestion), suggestion)
  end
  for row, row_suggestions in pairs(group_by_row(shown)) do
    mark_line(bufnr, row, row_suggestions, opts.virtual_text == "always")
  end
  return #shown
end

---Replaces the marks in `opts.rows` (the whole buffer by default) with the suggestions; see `add`.
---@param bufnr integer
---@param suggestions grammar_vim.Suggestion[]
---@param opts grammar_vim.RenderOptions|nil
---@return integer shown
function M.show(bufnr, suggestions, opts)
  opts = opts or {}
  M.clear(bufnr, opts.rows)
  return M.add(bufnr, suggestions, opts)
end

---Removes one span and forgets its suggestion; the line's sign follows the spans that remain, and goes with the last.
---@param bufnr integer
---@param extmark_id integer
function M.remove(bufnr, extmark_id)
  local position = vim.api.nvim_buf_get_extmark_by_id(bufnr, NAMESPACE, extmark_id, {})
  state.forget_extmark(bufnr, extmark_id)
  if #position == 0 then
    return
  end
  vim.api.nvim_buf_del_extmark(bufnr, NAMESPACE, extmark_id)
  refresh_line_mark(bufnr, position[1])
end

---Marks whose span currently covers the position, in extmark order. Staleness is not checked; see `is_stale`.
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@return grammar_vim.Mark[]
function M.marks_at(bufnr, row, col)
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, NAMESPACE, { row, col }, { row, col }, {
    overlap = true,
    details = true,
  })
  local covering = vim.tbl_filter(function(mark)
    return is_covering(mark, row, col)
  end, marks)
  return vim
    .iter(covering)
    :map(function(mark)
      return to_mark(bufnr, mark)
    end)
    :totable()
end

---@param bufnr integer
---@param extmark_id integer
---@return grammar_vim.Mark|nil mark Nil when the span is gone or the id is not a span
function M.mark_by_id(bufnr, extmark_id)
  local position = vim.api.nvim_buf_get_extmark_by_id(bufnr, NAMESPACE, extmark_id, { details = true })
  if #position == 0 then
    return nil
  end
  return to_mark(bufnr, { extmark_id, position[1], position[2], position[3] })
end

---Suggestions whose span currently covers the position, with `range` read from their extmark, in extmark order.
---Staleness is not checked; see `is_stale`.
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@return grammar_vim.Suggestion[]
function M.suggestions_at(bufnr, row, col)
  return vim.tbl_map(function(mark)
    return mark.suggestion
  end, M.marks_at(bufnr, row, col))
end

---Like `suggestions_at`, without the suggestions whose text no longer matches the buffer.
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@return grammar_vim.Suggestion[]
function M.fresh_suggestions_at(bufnr, row, col)
  return vim.tbl_filter(function(suggestion)
    return not M.is_stale(bufnr, suggestion)
  end, M.suggestions_at(bufnr, row, col))
end

---Suggestions whose text still matches the buffer, with `range` read from their extmark, in buffer order.
---@param bufnr integer
---@return grammar_vim.Suggestion[]
function M.suggestions(bufnr)
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, NAMESPACE, 0, -1, { details = true })
  return vim
    .iter(marks)
    :map(function(mark)
      return with_current_range(bufnr, mark)
    end)
    :filter(function(suggestion)
      return not M.is_stale(bufnr, suggestion)
    end)
    :totable()
end

---True when the text under the suggestion's range no longer equals the text that was checked.
---@param bufnr integer
---@param suggestion grammar_vim.Suggestion
---@return boolean
function M.is_stale(bufnr, suggestion)
  local range = suggestion.range
  -- Replacing a whole span moves its start mark past its end mark, inverting the range.
  if is_before_position(range.end_row, range.end_col, range.start_row, range.start_col) then
    return true
  end
  local text = vim.api.nvim_buf_get_text(bufnr, range.start_row, range.start_col, range.end_row, range.end_col, {})
  return table.concat(text, "\n") ~= suggestion.original
end

return M
