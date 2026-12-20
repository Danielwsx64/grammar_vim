local anchor = require("grammar_vim.anchor")
local api_key = require("grammar_vim.api_key")
local cursor_hint = require("grammar_vim.cursor_hint")
local filetype_filter = require("grammar_vim.filetype_filter")
local findings = require("grammar_vim.findings")
local http = require("grammar_vim.http")
local prompt = require("grammar_vim.prompt")
local provider_error = require("grammar_vim.provider_error")
local providers = require("grammar_vim.providers")
local render = require("grammar_vim.render")
local state = require("grammar_vim.state")

---@class grammar_vim.LineRange
---@field line1 integer 1-based, inclusive
---@field line2 integer 1-based, inclusive

---@class grammar_vim.CheckRun
---@field bufnr integer
---@field token integer
---@field lines string[]
---@field first_row integer 0-based row of `lines[1]`
---@field end_row integer 0-based exclusive end of the checked rows, -1 for the end of the buffer
---@field config grammar_vim.InternalConfig
---@field provider_name string
---@field provider_config grammar_vim.InternalProviderConfig
---@field adapter grammar_vim.Provider
---@field on_done fun(err: string|nil, count: integer|nil)

local M = {}

---@param run grammar_vim.CheckRun
---@return boolean
local function is_still_wanted(run)
  return vim.api.nvim_buf_is_valid(run.bufnr) and state.is_current(run.bufnr, run.token)
end

---@param lines string[]
---@return boolean
local function is_blank(lines)
  return vim.iter(lines):all(function(line)
    return vim.trim(line) == ""
  end)
end

---@param run grammar_vim.CheckRun
local function follow_cursor(run)
  if run.config.virtual_text ~= "cursor" then
    cursor_hint.disable(run.bufnr)
    return
  end
  cursor_hint.enable(run.bufnr)
  cursor_hint.refresh(run.bufnr)
end

---@param run grammar_vim.CheckRun
---@param response grammar_vim.HttpResponse
local function show_response(run, response)
  local found, parse_err = run.adapter.parse_response(response.status, response.body)
  if not found then
    run.on_done(run.provider_name .. " " .. parse_err)
    return
  end
  local suggestions = anchor.locate(findings.in_categories(found, run.config.categories), run.lines, run.first_row)
  local shown = render.show(run.bufnr, suggestions, {
    rows = { start_row = run.first_row, end_row = run.end_row },
    virtual_text = run.config.virtual_text,
  })
  follow_cursor(run)
  run.on_done(nil, shown)
end

---@param run grammar_vim.CheckRun
---@param err grammar_vim.HttpError|nil
---@param response grammar_vim.HttpResponse|nil
local function handle_response(run, err, response)
  if not is_still_wanted(run) or (err and err.kind == "cancelled") then
    return
  end
  state.track(run.bufnr, run.token, nil)
  if err then
    run.on_done(provider_error.describe({
      name = run.provider_name,
      provider = run.provider_config,
      timeout = run.config.timeout,
    }, err))
    return
  end
  show_response(run, response --[[@as grammar_vim.HttpResponse]])
end

---@param run grammar_vim.CheckRun
---@param key string|nil
local function send(run, key)
  local request_prompt = prompt.build({
    lines = run.lines,
    language = run.config.language,
    style_instruction = run.config.styles[run.config.style],
    categories = run.config.categories,
  })
  local request = run.adapter.build_request(request_prompt, run.provider_config, key)
  local job, err = http.post(request, { timeout = run.config.timeout }, function(http_err, response)
    handle_response(run, http_err, response)
  end)
  if not job then
    state.track(run.bufnr, run.token, nil)
    run.on_done(err)
    return
  end
  state.track(run.bufnr, run.token, job)
end

---@param run grammar_vim.CheckRun
---@param err string|nil
---@param key string|nil
local function handle_key(run, err, key)
  if not is_still_wanted(run) then
    return
  end
  state.track(run.bufnr, run.token, nil)
  if err then
    run.on_done("API key for " .. run.provider_name .. ": " .. err)
    return
  end
  send(run, key)
end

---@param run grammar_vim.CheckRun
local function resolve_key_then_send(run)
  if not api_key.is_required(run.provider_config) then
    send(run, nil)
    return
  end
  local job = api_key.resolve(run.provider_config, function(err, key)
    handle_key(run, err, key)
  end)
  state.track(run.bufnr, run.token, job)
end

---@param line_range grammar_vim.LineRange|nil
---@return integer first_row, integer end_row
local function rows_to_check(line_range)
  if not line_range then
    return 0, -1
  end
  return line_range.line1 - 1, line_range.line2
end

---Checks the buffer, or only `line_range`, in the background and marks what the provider flags; a check already
---running on the buffer is stopped. Calls `on_done` on the main loop with the number of marked suggestions.
---@param bufnr integer
---@param active_config grammar_vim.InternalConfig
---@param line_range grammar_vim.LineRange|nil Whole buffer when nil
---@param on_done fun(err: string|nil, count: integer|nil)
---@return true|nil ok, string|nil err Errors detected before anything was sent
function M.start(bufnr, active_config, line_range, on_done)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return nil, "buffer " .. bufnr .. " does not exist"
  end
  local refusal = filetype_filter.refusal(vim.bo[bufnr].filetype, active_config.filetypes)
  if refusal then
    return nil, refusal
  end
  local first_row, end_row = rows_to_check(line_range)
  local lines = vim.api.nvim_buf_get_lines(bufnr, first_row, end_row, false)
  if is_blank(lines) then
    return nil, "there is no text to check"
  end
  local provider_config = active_config.providers[active_config.provider]
  local adapter, adapter_err = providers.get(provider_config.adapter)
  if not adapter then
    return nil, adapter_err
  end
  resolve_key_then_send({
    bufnr = bufnr,
    token = state.begin(bufnr),
    lines = lines,
    first_row = first_row,
    end_row = end_row,
    config = active_config,
    provider_name = active_config.provider,
    provider_config = provider_config,
    adapter = adapter,
    on_done = on_done,
  })
  return true
end

return M
