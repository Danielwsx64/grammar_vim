local preview = require("grammar_vim.preview")
local render = require("grammar_vim.render")

-- CursorHold fires in normal mode only, so insert mode never opens the float.
local OPEN_EVENTS = { "CursorHold" }

local M = {}

---@param bufnr integer
---@return integer group
local function clear_autocmds(bufnr)
  local group = vim.api.nvim_create_augroup(render.AUGROUP, { clear = false })
  vim.api.nvim_clear_autocmds({ group = group, buffer = bufnr, event = OPEN_EVENTS })
  return group
end

-- preview.open() returns a window id, and a truthy return from an autocmd callback deletes the autocmd.
local function open_preview()
  preview.open()
end

---Opens the preview float when the cursor rests on a suggestion in the buffer. Safe to call repeatedly.
---@param bufnr integer
function M.enable(bufnr)
  local group = clear_autocmds(bufnr)
  vim.api.nvim_create_autocmd(OPEN_EVENTS, {
    group = group,
    buffer = bufnr,
    callback = open_preview,
  })
end

---True when the preview float opens on its own in the buffer.
---@param bufnr integer
---@return boolean
function M.is_enabled(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  local group = vim.api.nvim_create_augroup(render.AUGROUP, { clear = false })
  return #vim.api.nvim_get_autocmds({ group = group, buffer = bufnr, event = OPEN_EVENTS }) > 0
end

---@param bufnr integer
function M.disable(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  clear_autocmds(bufnr)
end

return M
