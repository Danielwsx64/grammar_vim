local config = require("grammar_vim.config")
local notify = require("grammar_vim.notify")
local render = require("grammar_vim.render")

---@alias grammar_vim.Direction "next"|"prev"

---@class grammar_vim.Position
---@field row integer 0-based
---@field col integer 0-based byte column

local M = {}

---@param position_one grammar_vim.Position
---@param position_two grammar_vim.Position
---@return boolean
local function is_before(position_one, position_two)
  if position_one.row ~= position_two.row then
    return position_one.row < position_two.row
  end
  return position_one.col < position_two.col
end

---@param suggestion grammar_vim.Suggestion
---@return grammar_vim.Position
local function start_of(suggestion)
  return { row = suggestion.range.start_row, col = suggestion.range.start_col }
end

---@type table<grammar_vim.Direction, fun(stops: grammar_vim.Position[], cursor: grammar_vim.Position, wrap: boolean): grammar_vim.Position|nil>
local FINDERS = {
  next = function(stops, cursor, wrap)
    local found = vim.iter(stops):find(function(stop)
      return is_before(cursor, stop)
    end)
    if found or not wrap then
      return found
    end
    return stops[1]
  end,
  prev = function(stops, cursor, wrap)
    local found = vim.iter(stops):rev():find(function(stop)
      return is_before(stop, cursor)
    end)
    if found or not wrap then
      return found
    end
    return stops[#stops]
  end,
}

---The stop to move to from `cursor`: the first one strictly after it (`"next"`) or the last one strictly before it
---(`"prev"`), wrapping around the ends when `wrap` is set.
---@param stops grammar_vim.Position[] In buffer order
---@param cursor grammar_vim.Position
---@param direction grammar_vim.Direction
---@param wrap boolean
---@return grammar_vim.Position|nil
function M.target(stops, cursor, direction, wrap)
  if #stops == 0 then
    return nil
  end
  return FINDERS[direction](stops, cursor, wrap)
end

---Moves the cursor of the current window to the start of the next or previous suggestion; reports when there is none.
---@param direction grammar_vim.Direction
---@return boolean moved
function M.jump(direction)
  local stops = vim.tbl_map(start_of, render.suggestions(vim.api.nvim_get_current_buf()))
  if #stops == 0 then
    notify.info("no suggestions in this buffer")
    return false
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local target = M.target(stops, { row = cursor[1] - 1, col = cursor[2] }, direction, config.get().wrap)
  if not target then
    notify.info("no more suggestions")
    return false
  end
  vim.api.nvim_win_set_cursor(0, { target.row + 1, target.col })
  return true
end

return M
