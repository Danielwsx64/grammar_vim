local api_key = require("grammar_vim.api_key")

local NETWORK_HINTS = {
  ollama = "is ollama serve running?",
}

---@class grammar_vim.ProviderErrorContext
---@field name string Provider entry name
---@field provider grammar_vim.InternalProviderConfig
---@field timeout integer Milliseconds

local M = {}

---@param status integer|nil
---@return string
local function status_suffix(status)
  if not status then
    return ""
  end
  return " (HTTP " .. status .. ")"
end

---@type table<grammar_vim.ErrorKind, fun(context: grammar_vim.ProviderErrorContext, err: grammar_vim.HttpError): string>
local DESCRIPTIONS = {
  auth = function(context, err)
    local source = api_key.describe_source(context.provider) or "api_key_env or api_key_cmd"
    return context.name .. " rejected the API key" .. status_suffix(err.status) .. "; check " .. source
  end,
  rate_limited = function(context)
    return context.name .. " is rate limiting requests; wait a moment and try again"
  end,
  network = function(context)
    return "could not reach "
      .. context.name
      .. " at "
      .. context.provider.base_url
      .. "; "
      .. (NETWORK_HINTS[context.provider.adapter] or "check the connection and base_url")
  end,
  bad_request = function(context, err)
    return context.name
      .. " rejected the request"
      .. status_suffix(err.status)
      .. "; check model "
      .. context.provider.model
      .. " and base_url"
  end,
  unavailable = function(context, err)
    return context.name .. " is unavailable" .. status_suffix(err.status) .. "; try again later"
  end,
  bad_response = function(context, err)
    return context.name .. " sent an unexpected reply" .. status_suffix(err.status)
  end,
  timeout = function(context)
    return context.name .. " did not answer within " .. context.timeout .. " ms; try again or raise timeout"
  end,
  cancelled = function()
    return "the check was cancelled"
  end,
}

---Turns a transport error into one actionable sentence. Never includes the key or any request or reply text.
---@param context grammar_vim.ProviderErrorContext
---@param err grammar_vim.HttpError
---@return string
function M.describe(context, err)
  return DESCRIPTIONS[err.kind](context, err)
end

return M
