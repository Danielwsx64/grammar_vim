local PREFIX = "[grammar_vim] "
local TITLE = "grammar_vim"

local M = {}

---@param message string
---@param level integer
local function send(message, level)
  vim.notify(PREFIX .. message, level, { title = TITLE })
end

---@param message string
function M.error(message)
  send(message, vim.log.levels.ERROR)
end

---@param message string
function M.warn(message)
  send(message, vim.log.levels.WARN)
end

---@param message string
function M.info(message)
  send(message, vim.log.levels.INFO)
end

return M
