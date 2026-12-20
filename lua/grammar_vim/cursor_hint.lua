local explanation = require("grammar_vim.explanation")
local render = require("grammar_vim.render")
local state = require("grammar_vim.state")

-- CursorMoved and TextChanged fire in normal mode only, so insert mode needs no check of its own.
local REFRESH_EVENTS = { "BufEnter", "CursorMoved", "TextChanged", "InsertLeave" }
local HIDE_EVENTS = { "InsertEnter", "BufLeave" }

local M = {}

---@param bufnr integer
local function hide(bufnr)
  local hint_id = state.hint_id(bufnr)
  state.set_hint_id(bufnr, nil)
  if not hint_id or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  vim.api.nvim_buf_del_extmark(bufnr, render.NAMESPACE, hint_id)
end

-- A remembered id that now belongs to a span must not be reused, or the hint would replace that span.
---@param bufnr integer
---@return integer|nil
local function reusable_hint_id(bufnr)
  local hint_id = state.hint_id(bufnr)
  if hint_id and state.suggestion_for(bufnr, hint_id) then
    return nil
  end
  return hint_id
end

---@param bufnr integer
---@param row integer
---@param suggestions grammar_vim.Suggestion[]
local function show(bufnr, row, suggestions)
  local hint_id = vim.api.nvim_buf_set_extmark(bufnr, render.NAMESPACE, row, 0, {
    id = reusable_hint_id(bufnr),
    virt_text = explanation.chunks(suggestions),
    virt_text_pos = "eol",
    strict = false,
  })
  state.set_hint_id(bufnr, hint_id)
end

---@param bufnr integer
---@return integer group
local function clear_autocmds(bufnr)
  local group = vim.api.nvim_create_augroup(render.AUGROUP, { clear = false })
  local events = vim.list_extend(vim.list_slice(REFRESH_EVENTS), HIDE_EVENTS)
  vim.api.nvim_clear_autocmds({ group = group, buffer = bufnr, event = events })
  return group
end

---Shows the explanation of the suggestions under the cursor at the end of its line, or hides it when there is none.
---@param bufnr integer
function M.refresh(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.api.nvim_get_current_buf() ~= bufnr then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row = cursor[1] - 1
  local fresh = render.fresh_suggestions_at(bufnr, row, cursor[2])
  if #fresh == 0 then
    hide(bufnr)
    return
  end
  show(bufnr, row, fresh)
end

---Makes the explanation follow the cursor in the buffer. Safe to call repeatedly.
---@param bufnr integer
function M.enable(bufnr)
  local group = clear_autocmds(bufnr)
  vim.api.nvim_create_autocmd(REFRESH_EVENTS, {
    group = group,
    buffer = bufnr,
    callback = function()
      M.refresh(bufnr)
    end,
  })
  vim.api.nvim_create_autocmd(HIDE_EVENTS, {
    group = group,
    buffer = bufnr,
    callback = function()
      hide(bufnr)
    end,
  })
end

---True when the explanation follows the cursor in the buffer.
---@param bufnr integer
---@return boolean
function M.is_enabled(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  local group = vim.api.nvim_create_augroup(render.AUGROUP, { clear = false })
  return #vim.api.nvim_get_autocmds({ group = group, buffer = bufnr, event = REFRESH_EVENTS }) > 0
end

---@param bufnr integer
function M.disable(bufnr)
  hide(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  clear_autocmds(bufnr)
end

return M
