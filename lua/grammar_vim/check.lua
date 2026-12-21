local anchor = require("grammar_vim.anchor")
local api_key = require("grammar_vim.api_key")
local chunk = require("grammar_vim.chunk")
local cursor_hint = require("grammar_vim.cursor_hint")
local cursor_preview = require("grammar_vim.cursor_preview")
local filetype_filter = require("grammar_vim.filetype_filter")
local findings = require("grammar_vim.findings")
local http = require("grammar_vim.http")
local prompt = require("grammar_vim.prompt")
local provider_error = require("grammar_vim.provider_error")
local providers = require("grammar_vim.providers")
local render = require("grammar_vim.render")
local state = require("grammar_vim.state")
local status = require("grammar_vim.status")

---@class grammar_vim.LineRange
---@field line1 integer 1-based, inclusive
---@field line2 integer 1-based, inclusive

---@class grammar_vim.CheckRun
---@field bufnr integer
---@field token integer
---@field chunks grammar_vim.Chunk[]
---@field chunk_index integer Chunk being sent or waited on
---@field first_row integer 0-based first checked row
---@field end_row integer 0-based exclusive end of the checked rows, -1 for the end of the buffer
---@field shown integer Suggestions marked so far
---@field key string|nil Kept in memory only, for the following chunks
---@field config grammar_vim.InternalConfig
---@field provider_name string
---@field provider_config grammar_vim.InternalProviderConfig
---@field adapter grammar_vim.Provider
---@field on_done fun(err: string|nil, count: integer|nil)

local M = {}

---@param run grammar_vim.CheckRun
---@return boolean
local function is_still_wanted(run)
  return vim.api.nvim_buf_is_loaded(run.bufnr) and state.is_current(run.bufnr, run.token)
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
local function follow_cursor_preview(run)
  if run.config.preview ~= "cursor" then
    cursor_preview.disable(run.bufnr)
    return
  end
  cursor_preview.enable(run.bufnr)
end

---@param run grammar_vim.CheckRun
local function end_run(run)
  state.finish(run.bufnr, run.token)
  status.announce(run.bufnr)
end

---@param run grammar_vim.CheckRun
---@param err string|nil
---@param count integer|nil
local function finish(run, err, count)
  end_run(run)
  run.on_done(err, count)
end

local send_chunk

---@param run grammar_vim.CheckRun
local function send_next_chunk(run)
  state.advance(run.bufnr, run.token)
  status.announce(run.bufnr)
  run.chunk_index = run.chunk_index + 1
  send_chunk(run)
end

-- Earlier marks stay until the first reply, and later chunks only add, so a chunk never clears another's marks.
---@param run grammar_vim.CheckRun
local function clear_before_first_chunk(run)
  if run.chunk_index ~= 1 then
    return
  end
  render.clear(run.bufnr, { start_row = run.first_row, end_row = run.end_row })
end

---@param run grammar_vim.CheckRun
---@param response grammar_vim.HttpResponse
local function show_response(run, response)
  local found, parse_err = run.adapter.parse_response(response.status, response.body)
  if not found then
    finish(run, run.provider_name .. " " .. parse_err)
    return
  end
  local current_chunk = run.chunks[run.chunk_index]
  local enabled = findings.in_categories(found, run.config.categories)
  local suggestions = anchor.locate(enabled, current_chunk.lines, current_chunk.first_row)
  clear_before_first_chunk(run)
  run.shown = run.shown + render.add(run.bufnr, suggestions, { virtual_text = run.config.virtual_text })
  follow_cursor(run)
  follow_cursor_preview(run)
  if run.chunk_index == #run.chunks then
    finish(run, nil, run.shown)
    return
  end
  send_next_chunk(run)
end

---@param run grammar_vim.CheckRun
---@param err grammar_vim.HttpError|nil
---@param response grammar_vim.HttpResponse|nil
local function handle_response(run, err, response)
  if not is_still_wanted(run) then
    return
  end
  state.track(run.bufnr, run.token, nil)
  -- Our own cancels make the token stale first, so this is curl killed from outside; a stop is never reported.
  if err and err.kind == "cancelled" then
    end_run(run)
    return
  end
  if err then
    finish(
      run,
      provider_error.describe({
        name = run.provider_name,
        provider = run.provider_config,
        timeout = run.config.timeout,
      }, err)
    )
    return
  end
  show_response(run, response --[[@as grammar_vim.HttpResponse]])
end

---@param run grammar_vim.CheckRun
send_chunk = function(run)
  local request_prompt = prompt.build({
    lines = run.chunks[run.chunk_index].lines,
    language = run.config.language,
    style_instruction = run.config.styles[run.config.style],
    categories = run.config.categories,
  })
  local request = run.adapter.build_request(request_prompt, run.provider_config, run.key)
  local job, err = http.post(request, { timeout = run.config.timeout }, function(http_err, response)
    handle_response(run, http_err, response)
  end)
  if not job then
    finish(run, err)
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
    finish(run, "API key for " .. run.provider_name .. ": " .. err)
    return
  end
  run.key = key
  send_chunk(run)
end

---@param run grammar_vim.CheckRun
local function resolve_key_then_send(run)
  if not api_key.is_required(run.provider_config) then
    send_chunk(run)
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
---running on the buffer is stopped. Long text is sent one chunk at a time and each chunk's marks appear as its reply
---arrives. Calls `on_done` with the number of marked suggestions, unless the check is cancelled, replaced or its
---buffer closed. Failures to start the first request (such as curl missing) reach `on_done` before `start` returns;
---everything later arrives on the main loop.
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
  local chunks = chunk.split(lines, first_row, active_config.chunk_size)
  if #chunks == 0 then
    return nil, "there is no text to check"
  end
  local provider_config = active_config.providers[active_config.provider]
  local adapter, adapter_err = providers.get(provider_config.adapter)
  if not adapter then
    return nil, adapter_err
  end
  render.forget_on_unload(bufnr)
  resolve_key_then_send({
    bufnr = bufnr,
    token = state.begin(bufnr, active_config.provider, #chunks),
    chunks = chunks,
    chunk_index = 1,
    first_row = first_row,
    end_row = end_row,
    shown = 0,
    config = active_config,
    provider_name = active_config.provider,
    provider_config = provider_config,
    adapter = adapter,
    on_done = on_done,
  })
  status.announce(bufnr)
  return true
end

---Stops the check running on the buffer; marks it already showed stay.
---@param bufnr integer
---@return boolean cancelled False when no check was running
function M.cancel(bufnr)
  if not state.cancel(bufnr) then
    return false
  end
  status.announce(bufnr)
  return true
end

---Stops the running check and removes every mark from the buffer.
---@param bufnr integer
---@return true|nil ok, string|nil err
function M.clear(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return nil, "buffer " .. bufnr .. " does not exist"
  end
  M.cancel(bufnr)
  cursor_hint.disable(bufnr)
  cursor_preview.disable(bufnr)
  render.clear(bufnr)
  return true
end

return M
