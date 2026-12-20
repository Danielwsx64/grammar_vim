local cursor_hint = require("grammar_vim.cursor_hint")
local explanation = require("grammar_vim.explanation")
local fix = require("grammar_vim.fix")
local render = require("grammar_vim.render")
local suggestion_order = require("grammar_vim.suggestion_order")

local NO_SUGGESTION_MESSAGE = "no suggestion under the cursor"

---@alias grammar_vim.CursorActionName "apply"|"dismiss"

---@alias grammar_vim.ReportLevel "info"|"warn"

---@class grammar_vim.CursorAction
---@field act fun(bufnr: integer, extmark_id: integer): true|nil, string|nil
---@field is_candidate fun(mark: grammar_vim.Mark): boolean
---@field prompt string

local M = {}

---@type table<grammar_vim.CursorActionName, grammar_vim.CursorAction>
local ACTIONS = {
  apply = {
    act = fix.apply,
    is_candidate = function(mark)
      return mark.suggestion.fix ~= "none"
    end,
    prompt = "Apply which suggestion?",
  },
  dismiss = {
    act = fix.dismiss,
    is_candidate = function()
      return true
    end,
    prompt = "Dismiss which suggestion?",
  },
}

---@param bufnr integer
---@param row integer
---@param col integer
---@return boolean pruned
local function remove_stale(bufnr, row, col)
  local stale = vim.tbl_filter(function(mark)
    return render.is_stale(bufnr, mark.suggestion)
  end, render.marks_at(bufnr, row, col))
  for _, mark in ipairs(stale) do
    render.remove(bufnr, mark.extmark_id)
  end
  return #stale > 0
end

-- A fresh mark the user still sees explains more than stale ones that are already gone.
---@param pruned boolean
---@param has_fresh boolean
---@return string message, grammar_vim.ReportLevel level
local function empty_reason(pruned, has_fresh)
  if has_fresh then
    return fix.NO_DIRECT_FIX_MESSAGE, "warn"
  end
  if pruned then
    return fix.STALE_MESSAGE, "warn"
  end
  return NO_SUGGESTION_MESSAGE, "info"
end

---@param marks grammar_vim.Mark[]
---@return grammar_vim.Mark[]
local function in_buffer_order(marks)
  local mark_of = {}
  for _, mark in ipairs(marks) do
    mark_of[mark.suggestion] = mark
  end
  local suggestions = vim.tbl_map(function(mark)
    return mark.suggestion
  end, marks)
  return vim.tbl_map(function(suggestion)
    return mark_of[suggestion]
  end, suggestion_order.sort(suggestions))
end

---@param mark grammar_vim.Mark
---@return string
local function label(mark)
  return explanation.describe(mark.suggestion)
end

---@param bufnr integer
---@param action grammar_vim.CursorAction
---@param mark grammar_vim.Mark|nil Nil when the choice was cancelled
---@param on_done fun(err: string|nil, level: grammar_vim.ReportLevel|nil)
local function act(bufnr, action, mark, on_done)
  if not mark then
    on_done(nil)
    return
  end
  local _ok, err = action.act(bufnr, mark.extmark_id)
  -- Dismissing changes no text, so no TextChanged refreshes the hint on its own.
  if cursor_hint.is_enabled(bufnr) then
    cursor_hint.refresh(bufnr)
  end
  if not err then
    on_done(nil)
    return
  end
  on_done(err, "warn")
end

---@param name grammar_vim.CursorActionName
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@param on_done fun(err: string|nil, level: grammar_vim.ReportLevel|nil)
local function run(name, bufnr, row, col, on_done)
  local action = ACTIONS[name]
  local pruned = remove_stale(bufnr, row, col)
  local fresh = render.marks_at(bufnr, row, col)
  local candidates = in_buffer_order(vim.tbl_filter(action.is_candidate, fresh))
  if #candidates == 0 then
    on_done(empty_reason(pruned, #fresh > 0))
    return
  end
  if #candidates == 1 then
    act(bufnr, action, candidates[1], on_done)
    return
  end
  -- The choice may arrive after the buffer changed; `fix` reads the mark again by id and refuses stale text.
  vim.ui.select(candidates, { prompt = action.prompt, format_item = label }, function(choice)
    act(bufnr, action, choice, on_done)
  end)
end

---Applies the suggestion covering the position, asking with `vim.ui.select` when several overlap. Marks whose text
---changed are removed first. `on_done` gets nil on success or when the choice was cancelled, otherwise the reason and
---how loudly to report it.
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@param on_done fun(err: string|nil, level: grammar_vim.ReportLevel|nil)
function M.apply(bufnr, row, col, on_done)
  run("apply", bufnr, row, col, on_done)
end

---Dismisses the suggestion covering the position, asking with `vim.ui.select` when several overlap; see `apply`.
---@param bufnr integer
---@param row integer 0-based
---@param col integer 0-based byte column
---@param on_done fun(err: string|nil, level: grammar_vim.ReportLevel|nil)
function M.dismiss(bufnr, row, col, on_done)
  run("dismiss", bufnr, row, col, on_done)
end

return M
