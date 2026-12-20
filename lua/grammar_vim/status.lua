local state = require("grammar_vim.state")

local EVENT = "GrammarVimStatus"

local M = {}

M.EVENT = EVENT

---Short progress text for a statusline: empty when no check is running on the buffer.
---@param bufnr integer
---@return string
function M.line(bufnr)
  local progress = state.progress(bufnr)
  if not progress then
    return ""
  end
  if progress.total <= 1 then
    return "grammar: " .. progress.provider_name .. "…"
  end
  return string.format("grammar: %s %d/%d", progress.provider_name, progress.done + 1, progress.total)
end

---Fires `User GrammarVimStatus` so that statuslines can redraw.
---@param bufnr integer
function M.announce(bufnr)
  vim.api.nvim_exec_autocmds("User", { pattern = EVENT, modeline = false, data = { bufnr = bufnr } })
end

return M
