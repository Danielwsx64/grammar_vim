local KEY_COMMAND_TIMEOUT_MS = 10000

local M = {}

---@param provider grammar_vim.InternalProviderConfig
---@return string|nil
local function env_name(provider)
  if type(provider.api_key_env) == "string" then
    return provider.api_key_env --[[@as string]]
  end
  return nil
end

---@param name string
---@return string|nil api_key, string|nil err
local function read_env(name)
  local value = vim.trim(vim.env[name] or "")
  if value == "" then
    return nil, name .. " is not set; export it or set api_key_cmd"
  end
  -- The key ends up in a curl config file, where an embedded newline would inject extra options.
  if value:find("[%c%s]") then
    return nil, name .. " contains spaces or control characters"
  end
  return value
end

---@param command string[]
---@return string
local function executable_name(command)
  return vim.fs.basename(command[1]:match("^%S*"))
end

---@param completed vim.SystemCompleted
---@return string|nil api_key, string|nil err
local function key_from_command_result(completed)
  if completed.code == 124 then
    return nil, "api_key_cmd timed out"
  end
  if completed.signal ~= 0 then
    return nil, "api_key_cmd was killed by signal " .. completed.signal
  end
  if completed.code ~= 0 then
    return nil, "api_key_cmd failed with exit code " .. completed.code
  end
  -- Password managers such as pass print the secret on the first line and metadata after it.
  local api_key = vim.trim((completed.stdout or ""):match("^[^\n]*"))
  if api_key == "" then
    return nil, "api_key_cmd printed nothing"
  end
  if api_key:find("[%c%s]") then
    return nil, "api_key_cmd printed a key with spaces or control characters"
  end
  return api_key
end

---@param command string[]
---@param timeout_ms integer
---@param on_exit fun(completed: vim.SystemCompleted)|nil
---@return vim.SystemObj|nil job, string|nil err
local function start_command(command, timeout_ms, on_exit)
  if vim.fn.executable(command[1]) ~= 1 then
    return nil, "api_key_cmd executable not found: " .. executable_name(command)
  end
  return vim.system(command, { text = true, timeout = timeout_ms }, on_exit)
end

---@param provider grammar_vim.InternalProviderConfig
---@return boolean
function M.is_required(provider)
  return provider.api_key_cmd ~= nil or env_name(provider) ~= nil
end

---Names where the key comes from without revealing it or the command's arguments.
---@param provider grammar_vim.InternalProviderConfig
---@return string|nil
function M.describe_source(provider)
  if provider.api_key_cmd then
    return "api_key_cmd (" .. executable_name(provider.api_key_cmd) .. ")"
  end
  local name = env_name(provider)
  if name then
    return "environment variable " .. name
  end
  return nil
end

---Blocks until the key is resolved. Only for synchronous callers such as `:checkhealth`.
---@param provider grammar_vim.InternalProviderConfig
---@param timeout_ms integer|nil Key command timeout, defaults to 10000
---@return string|nil api_key, string|nil err
function M.resolve_now(provider, timeout_ms)
  if provider.api_key_cmd then
    local job, err = start_command(provider.api_key_cmd, timeout_ms or KEY_COMMAND_TIMEOUT_MS, nil)
    if not job then
      return nil, err
    end
    -- checkhealth cannot be asynchronous, so this is the one place allowed to wait on a process.
    return key_from_command_result(job:wait())
  end
  local name = env_name(provider)
  if not name then
    return nil, "no API key source configured"
  end
  return read_env(name)
end

---Resolves the key in the background. Calls `on_done` on the main loop.
---@param provider grammar_vim.InternalProviderConfig
---@param on_done fun(err: string|nil, api_key: string|nil)
---@param timeout_ms integer|nil Key command timeout, defaults to 10000
---@return vim.SystemObj|nil job The running key command, for cancellation; nil when no command was started
function M.resolve(provider, on_done, timeout_ms)
  if not provider.api_key_cmd then
    local api_key, err = M.resolve_now(provider)
    vim.schedule(function()
      on_done(err, api_key)
    end)
    return nil
  end
  local job, start_err = start_command(provider.api_key_cmd, timeout_ms or KEY_COMMAND_TIMEOUT_MS, function(completed)
    local api_key, err = key_from_command_result(completed)
    vim.schedule(function()
      on_done(err, api_key)
    end)
  end)
  if start_err then
    vim.schedule(function()
      on_done(start_err, nil)
    end)
  end
  return job
end

return M
