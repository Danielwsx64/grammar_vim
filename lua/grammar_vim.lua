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

---@param err string|nil
---@param level grammar_vim.ReportLevel|nil
local function report_action(err, level)
  if not err then
    return
  end
  notify[level or "warn"](err)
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
    return
  end
  -- A failure before anything was sent, such as curl missing, has already been reported.
  if require("grammar_vim.state").progress(bufnr) then
    notify.info(active_config.provider .. " is checking...")
  end
end

---Stops the check running on the buffer; marks it already showed stay.
---@param bufnr integer|nil Defaults to the current buffer
function M.cancel(bufnr)
  if not require("grammar_vim.check").cancel(bufnr or vim.api.nvim_get_current_buf()) then
    notify.info("no check is running in this buffer")
    return
  end
  notify.info("check cancelled")
end

---Stops the running check and removes every mark from the buffer.
---@param bufnr integer|nil Defaults to the current buffer
function M.clear(bufnr)
  local ok, err = require("grammar_vim.check").clear(bufnr or vim.api.nvim_get_current_buf())
  if not ok then
    notify.error(err --[[@as string]])
  end
end

---Moves the cursor to the start of the next suggestion in the current buffer.
function M.next()
  require("grammar_vim.navigate").jump("next")
end

---Moves the cursor to the start of the previous suggestion in the current buffer.
function M.prev()
  require("grammar_vim.navigate").jump("prev")
end

---Opens a float with the category, original text, fix and explanation of each suggestion under the cursor.
function M.preview()
  local _winid, err = require("grammar_vim.preview").open()
  if err then
    notify.info(err)
  end
end

---@param name grammar_vim.CursorActionName
local function act_under_cursor(name)
  local cursor_action = require("grammar_vim.cursor_action")
  local cursor = vim.api.nvim_win_get_cursor(0)
  cursor_action[name](vim.api.nvim_get_current_buf(), cursor[1] - 1, cursor[2], report_action)
end

---Replaces the text of the suggestion under the cursor with its fix, as one undo step; asks which one when several
---overlap. Refuses when the text changed since the check.
function M.apply()
  act_under_cursor("apply")
end

---Removes the mark of the suggestion under the cursor and leaves the text as it is; asks which one when several
---overlap.
function M.dismiss()
  act_under_cursor("dismiss")
end

---Progress of the check running on the buffer, for a statusline: empty when idle. Redraw on `User GrammarVimStatus`.
---@param bufnr integer|nil Defaults to the current buffer
---@return string
function M.status(bufnr)
  return require("grammar_vim.status").line(bufnr or vim.api.nvim_get_current_buf())
end

return M
