---@class grammar_vim.Config

local M = {}

---@type grammar_vim.Config
M.options = {}

---@param opts grammar_vim.Config|nil
function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", {}, vim.g.grammar_vim or {}, opts or {})
end

return M
