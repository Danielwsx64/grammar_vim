local findings = require("grammar_vim.findings")

local DEFAULT_API_VERSION = "2023-06-01"
local MAX_TOKENS = 8192
local TOOL_NAME = "report_suggestions"

local M = {}

---@param base_url string
---@return string
local function messages_url(base_url)
  return (base_url:gsub("/+$", "")) .. "/v1/messages"
end

---@param content any
---@return table|nil
local function find_tool_input(content)
  if not vim.islist(content) then
    return nil
  end
  local block = vim.iter(content):find(function(candidate)
    return type(candidate) == "table" and candidate.type == "tool_use" and candidate.name == TOOL_NAME
  end)
  return block and block.input
end

---@param request_prompt grammar_vim.Prompt
---@param provider_config grammar_vim.InternalProviderConfig
---@param api_key string|nil
---@return grammar_vim.HttpRequest
function M.build_request(request_prompt, provider_config, api_key)
  return {
    url = messages_url(provider_config.base_url),
    headers = {
      ["anthropic-version"] = provider_config.api_version or DEFAULT_API_VERSION,
      ["content-type"] = "application/json",
      ["x-api-key"] = api_key or "",
    },
    body = vim.json.encode({
      model = provider_config.model,
      max_tokens = MAX_TOKENS,
      temperature = provider_config.temperature,
      system = request_prompt.system,
      messages = { { role = "user", content = request_prompt.user } },
      tools = {
        {
          name = TOOL_NAME,
          description = "Report every suggestion found in the text.",
          input_schema = request_prompt.schema,
        },
      },
      tool_choice = { type = "tool", name = TOOL_NAME },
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
  if reply.stop_reason == "max_tokens" then
    return nil, "reply was cut off before it was complete"
  end
  local input = find_tool_input(reply.content)
  if not input then
    return nil, "reply did not contain the suggestion list"
  end
  return findings.from_payload(input)
end

return M
