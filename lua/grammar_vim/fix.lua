local render = require("grammar_vim.render")

local STALE_MESSAGE = "the text changed since the check; the outdated suggestion was removed"
local NO_DIRECT_FIX_MESSAGE = "this suggestion has no direct fix; dismiss it instead"

local M = {}

M.STALE_MESSAGE = STALE_MESSAGE
M.NO_DIRECT_FIX_MESSAGE = NO_DIRECT_FIX_MESSAGE

---@param line string
---@param start_col integer 0-based
---@param end_col integer 0-based, exclusive
---@return integer start_col, integer end_col
local function deletion_columns(line, start_col, end_col)
  local index_before = start_col
  local index_after = end_col + 1
  if line:sub(index_before, index_before) == " " then
    return start_col - 1, end_col
  end
  if line:sub(index_after, index_after) == " " then
    return start_col, end_col + 1
  end
  return start_col, end_col
end

---@param bufnr integer
---@param mark grammar_vim.Mark
local function replace(bufnr, mark)
  local range = mark.suggestion.range
  render.remove(bufnr, mark.extmark_id)
  vim.api.nvim_buf_set_text(
    bufnr,
    range.start_row,
    range.start_col,
    range.end_row,
    range.end_col,
    { mark.suggestion.replacement }
  )
end

-- Clearing the row first keeps its other marks from sliding onto the next line once the line is gone. set_lines,
-- not set_text, because only it removes the line break as well; it is still one undo step.
---@param bufnr integer
---@param row integer
local function delete_line(bufnr, row)
  render.clear(bufnr, { start_row = row, end_row = row + 1 })
  vim.api.nvim_buf_set_lines(bufnr, row, row + 1, true, {})
end

---@param bufnr integer
---@param mark grammar_vim.Mark
local function delete(bufnr, mark)
  local range = mark.suggestion.range
  local line = vim.api.nvim_buf_get_lines(bufnr, range.start_row, range.start_row + 1, true)[1]
  if vim.trim(line) == mark.suggestion.original then
    delete_line(bufnr, range.start_row)
    return
  end
  local start_col, end_col = deletion_columns(line, range.start_col, range.end_col)
  render.remove(bufnr, mark.extmark_id)
  vim.api.nvim_buf_set_text(bufnr, range.start_row, start_col, range.start_row, end_col, { "" })
end

---@type table<grammar_vim.FixKind, fun(bufnr: integer, mark: grammar_vim.Mark)>
local EDITS = {
  replace = replace,
  delete = delete,
}

---@param bufnr integer
---@param extmark_id integer
---@return grammar_vim.Mark|nil mark, string|nil err
local function find_mark(bufnr, extmark_id)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return nil, "the buffer is gone"
  end
  local mark = render.mark_by_id(bufnr, extmark_id)
  if not mark then
    return nil, "the suggestion is gone"
  end
  return mark
end

---Applies one suggestion as a single undo step and removes its mark. A deletion that covers a whole line removes
---the line; a partial one also removes one adjacent space. A suggestion whose text changed is refused and its mark
---removed, without touching the buffer.
---@param bufnr integer
---@param extmark_id integer
---@return true|nil ok, string|nil err
function M.apply(bufnr, extmark_id)
  local mark, err = find_mark(bufnr, extmark_id)
  if not mark then
    return nil, err
  end
  if render.is_stale(bufnr, mark.suggestion) then
    render.remove(bufnr, extmark_id)
    return nil, STALE_MESSAGE
  end
  local edit = EDITS[mark.suggestion.fix]
  if not edit then
    return nil, NO_DIRECT_FIX_MESSAGE
  end
  if not vim.bo[bufnr].modifiable then
    return nil, "the buffer is not modifiable"
  end
  edit(bufnr, mark)
  return true
end

---Removes one suggestion's mark and leaves the text as it is.
---@param bufnr integer
---@param extmark_id integer
---@return true|nil ok, string|nil err
function M.dismiss(bufnr, extmark_id)
  local mark, err = find_mark(bufnr, extmark_id)
  if not mark then
    return nil, err
  end
  render.remove(bufnr, mark.extmark_id)
  return true
end

return M
