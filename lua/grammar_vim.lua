local config = require("grammar_vim.config")
local notify = require("grammar_vim.notify")

local M = {}

---Optional: the plugin works with defaults and `vim.g.grammar_vim`. Invalid options are reported once and the
---previous valid configuration stays active.
---@param opts grammar_vim.Config|nil
function M.setup(opts)
  local ok, err = config.apply(opts)
  if not ok then
    notify.error(err --[[@as string]])
  end
end

return M
