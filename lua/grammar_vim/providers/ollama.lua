local findings = require("grammar_vim.findings")

local M = {}

---@param api_key string|nil
---@return table<string, string>
local function request_headers(api_key)
  local headers = { ["content-type"] = "application/json" }
  if api_key then
    headers["authorization"] = "Bearer " .. api_key
  end
  return headers
end

-- num_ctx matters because Ollama silently drops the start of a prompt longer than its context window, which holds
-- the instructions.
---@param provider_config grammar_vim.InternalProviderConfig
---@return table|nil
local function request_options(provider_config)
  local options = { num_ctx = provider_config.num_ctx, temperature = provider_config.temperature }
  if vim.tbl_isempty(options) then
    return nil
  end
  return options
end

---@param request_prompt grammar_vim.Prompt
---@param provider_config grammar_vim.InternalProviderConfig
---@param api_key string|nil Only for servers behind an authenticating proxy
---@return grammar_vim.HttpRequest
function M.build_request(request_prompt, provider_config, api_key)
  return {
    url = (provider_config.base_url:gsub("/+$", "")) .. "/api/chat",
    headers = request_headers(api_key),
    body = vim.json.encode({
      model = provider_config.model,
      stream = false,
      options = request_options(provider_config),
      format = request_prompt.schema,
      messages = {
        { role = "system", content = request_prompt.system },
        { role = "user", content = request_prompt.user },
      },
    }),
  }
end

---@param _status integer
---@param body string
---@return grammar_vim.Finding[]|nil findings, string|nil err
function M.parse_response(_status, body)
  local ok, reply = pcall(vim.json.decode, body, { luanil = { object = true, array = true } })
  if not ok or type(reply) ~= "table" then
    return nil, "reply was not valid JSON"
  end
  if reply.done_reason == "length" then
    return nil, "reply was cut off before it was complete"
  end
  local content = type(reply.message) == "table" and reply.message.content
  if type(content) ~= "string" then
    return nil, "reply did not contain the suggestion list"
  end
  local decoded, payload = pcall(vim.json.decode, content, { luanil = { object = true, array = true } })
  if not decoded then
    return nil, "reply was not valid JSON"
  end
  return findings.from_payload(payload)
end

return M
