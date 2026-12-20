local config = require("grammar_vim.config")
local notify = require("grammar_vim.notify")

---@class grammar_vim.CheckOptions
---@field bufnr? integer Defaults to the current buffer
---@field line_range? grammar_vim.LineRange Only these lines; the whole buffer when omitted

local M = {}

---@param provider_name string
---@param err string|nil
---@param count integer|nil
local function report_check(provider_name, err, count)
  if err then
    notify.error(err)
    return
  end
  if count == 0 then
    notify.info(provider_name .. " found nothing to fix; the text looks clean")
  end
end

---Optional: the plugin works with defaults and `vim.g.grammar_vim`. Invalid options are reported once and the
---previous valid configuration stays active.
---@param opts grammar_vim.Config|nil
function M.setup(opts)
  local ok, err = config.apply(opts)
  if not ok then
    notify.error(err --[[@as string]])
  end
end

---Checks the buffer, or a line range, in the background and marks every flagged span; reports failures once.
---@param opts grammar_vim.CheckOptions|nil
function M.check(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  local active_config, config_err = config.get()
  -- A rejected config must never silently fall back to sending the text to a default provider.
  if config_err then
    notify.error("invalid configuration: " .. config_err .. "; fix it before checking")
    return
  end
  -- Required here so that setup() at startup does not load the whole check pipeline.
  local ok, err = require("grammar_vim.check").start(bufnr, active_config, opts.line_range, function(check_err, count)
    report_check(active_config.provider, check_err, count)
  end)
  if not ok then
    notify.error(err --[[@as string]])
  end
end

return M
