local findings = require("grammar_vim.findings")

local SCHEMA_NAME = "suggestions"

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

---@param reply table
---@return table|nil message, string|nil err
local function first_message(reply)
  local choice = vim.islist(reply.choices) and reply.choices[1]
  if type(choice) ~= "table" or type(choice.message) ~= "table" then
    return nil, "reply did not contain the suggestion list"
  end
  if choice.finish_reason == "length" then
    return nil, "reply was cut off before it was complete"
  end
  if choice.finish_reason == "content_filter" then
    return nil, "blocked the reply (content_filter)"
  end
  if choice.message.refusal then
    return nil, "refused to review the text"
  end
  return choice.message
end

---@param request_prompt grammar_vim.Prompt
---@param provider_config grammar_vim.InternalProviderConfig
---@param api_key string|nil
---@return grammar_vim.HttpRequest
function M.build_request(request_prompt, provider_config, api_key)
  return {
    url = (provider_config.base_url:gsub("/+$", "")) .. "/chat/completions",
    headers = request_headers(api_key),
    body = vim.json.encode({
      model = provider_config.model,
      temperature = provider_config.temperature,
      messages = {
        { role = "system", content = request_prompt.system },
        { role = "user", content = request_prompt.user },
      },
      response_format = {
        type = "json_schema",
        json_schema = { name = SCHEMA_NAME, strict = true, schema = request_prompt.schema },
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
  local message, message_err = first_message(reply)
  if not message then
    return nil, message_err
  end
  if type(message.content) ~= "string" then
    return nil, "reply did not contain the suggestion list"
  end
  local decoded, payload = pcall(vim.json.decode, message.content, { luanil = { object = true, array = true } })
  if not decoded then
    return nil, "reply was not valid JSON"
  end
  return findings.from_payload(payload)
end

return M
