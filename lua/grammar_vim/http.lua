local STATUS_MARKER = "\n__grammar_vim_status__:"

local CONFIG_FILE_MODE = 384 -- 0600: the file holds the API key header

local TIMEOUT_EXIT_CODE = 124
local CURL_TIMEOUT_EXIT_CODE = 28

local STATUS_KINDS = {
  [400] = "bad_request",
  [401] = "auth",
  [403] = "auth",
  [404] = "bad_request",
  [422] = "bad_request",
  [429] = "rate_limited",
  [529] = "unavailable",
}

---@alias grammar_vim.ErrorKind "auth"|"rate_limited"|"network"|"bad_request"|"unavailable"|"bad_response"|"timeout"|"cancelled"

---@class grammar_vim.HttpRequest
---@field url string
---@field headers table<string, string>
---@field body string

---@class grammar_vim.HttpResponse
---@field status integer
---@field body string

---@class grammar_vim.HttpError
---@field kind grammar_vim.ErrorKind
---@field status? integer

---@class grammar_vim.HttpOptions
---@field timeout integer Milliseconds

local M = {}

---@param value string
---@return string
local function quote_config_value(value)
  return '"' .. value:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
end

---@param headers table<string, string>
---@return string
local function render_config(headers)
  local lines = {}
  for name, value in vim.spairs(headers) do
    table.insert(lines, "header = " .. quote_config_value(name .. ": " .. value))
  end
  return table.concat(lines, "\n") .. "\n"
end

---@param headers table<string, string>
---@return boolean
local function has_unsafe_header(headers)
  for name, value in pairs(headers) do
    if (name .. value):find("%c") then
      return true
    end
  end
  return false
end

---@param content string
---@return string|nil path, string|nil err
local function write_private_file(content)
  local path = vim.fn.tempname()
  local fd = vim.uv.fs_open(path, "wx", CONFIG_FILE_MODE)
  if not fd then
    return nil, "could not create the request file"
  end
  local written = vim.uv.fs_write(fd, content)
  vim.uv.fs_close(fd)
  if written ~= #content then
    vim.uv.fs_unlink(path)
    return nil, "could not write the request file"
  end
  return path
end

---@param status integer
---@return grammar_vim.ErrorKind|nil
local function kind_for_status(status)
  if status >= 200 and status < 300 then
    return nil
  end
  if STATUS_KINDS[status] then
    return STATUS_KINDS[status]
  end
  if status >= 500 then
    return "unavailable"
  end
  return "bad_response"
end

---@param completed vim.SystemCompleted
---@return grammar_vim.ErrorKind|nil
local function kind_for_exit(completed)
  -- vim.system reports its own timeout as exit code 124 together with SIGTERM.
  if completed.code == TIMEOUT_EXIT_CODE then
    return "timeout"
  end
  if completed.signal ~= 0 then
    return "cancelled"
  end
  if completed.code == CURL_TIMEOUT_EXIT_CODE then
    return "timeout"
  end
  if completed.code ~= 0 then
    return "network"
  end
  return nil
end

---@param completed vim.SystemCompleted
---@return grammar_vim.HttpError|nil err, grammar_vim.HttpResponse|nil response
local function to_result(completed)
  local exit_kind = kind_for_exit(completed)
  if exit_kind then
    return { kind = exit_kind }
  end
  local stdout = completed.stdout or ""
  local marker_start = stdout:find(STATUS_MARKER, 1, true)
  local status = marker_start and tonumber(stdout:sub(marker_start + #STATUS_MARKER))
  if not status then
    return { kind = "bad_response" }
  end
  local status_kind = kind_for_status(status)
  if status_kind then
    return { kind = status_kind, status = status }
  end
  return nil, { status = status, body = stdout:sub(1, marker_start - 1) }
end

---Sends a POST through curl. Headers travel in a private temp file and the body over stdin, so neither the key
---nor the text appears in the process list. Calls `on_done` on the main loop.
---@param request grammar_vim.HttpRequest
---@param opts grammar_vim.HttpOptions
---@param on_done fun(err: grammar_vim.HttpError|nil, response: grammar_vim.HttpResponse|nil)
---@return vim.SystemObj|nil job, string|nil err
function M.post(request, opts, on_done)
  if vim.fn.executable("curl") ~= 1 then
    return nil, "curl not found on $PATH"
  end
  if has_unsafe_header(request.headers) then
    return nil, "a request header contains control characters"
  end
  local config_path, write_err = write_private_file(render_config(request.headers))
  if not config_path then
    return nil, write_err
  end
  local command = {
    "curl",
    "-q",
    "--silent",
    "--show-error",
    "--config",
    config_path,
    "--request",
    "POST",
    "--data-binary",
    "@-",
    "--write-out",
    STATUS_MARKER .. "%{http_code}",
    "--url",
    request.url,
  }
  local ok, job = pcall(
    vim.system,
    command,
    { text = true, stdin = request.body, timeout = opts.timeout },
    function(completed)
      vim.uv.fs_unlink(config_path)
      local err, response = to_result(completed)
      vim.schedule(function()
        on_done(err, response)
      end)
    end
  )
  if not ok then
    vim.uv.fs_unlink(config_path)
    return nil, "could not start curl"
  end
  return job
end

return M
