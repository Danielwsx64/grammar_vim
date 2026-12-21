local findings = require("grammar_vim.findings")

local DEFAULT_API_VERSION = "v1beta"

local BLOCKING_FINISH_REASONS = {
  SAFETY = true,
  RECITATION = true,
  BLOCKLIST = true,
  PROHIBITED_CONTENT = true,
  SPII = true,
}

local M = {}

---@param provider_config grammar_vim.InternalProviderConfig
---@return string
local function generate_url(provider_config)
  return string.format(
    "%s/%s/models/%s:generateContent",
    (provider_config.base_url:gsub("/+$", "")),
    provider_config.api_version or DEFAULT_API_VERSION,
    provider_config.model
  )
end

---@param candidate table
---@return string|nil
local function candidate_text(candidate)
  local content = type(candidate.content) == "table" and candidate.content or {}
  local first_part = vim.islist(content.parts) and content.parts[1] or nil
  if type(first_part) ~= "table" then
    return nil
  end
  return first_part.text
end

---@param reply table
---@return string|nil err
local function unusable_reply_reason(reply)
  local feedback = type(reply.promptFeedback) == "table" and reply.promptFeedback or {}
  if feedback.blockReason then
    return "blocked the text (" .. tostring(feedback.blockReason) .. ")"
  end
  local candidate = vim.islist(reply.candidates) and reply.candidates[1]
  if type(candidate) ~= "table" then
    return "reply did not contain the suggestion list"
  end
  if candidate.finishReason == "MAX_TOKENS" then
    return "reply was cut off before it was complete"
  end
  if BLOCKING_FINISH_REASONS[candidate.finishReason] then
    return "blocked the reply (" .. candidate.finishReason .. ")"
  end
  return nil
end

---@param request_prompt grammar_vim.Prompt
---@param provider_config grammar_vim.InternalProviderConfig
---@param api_key string|nil
---@return grammar_vim.HttpRequest
function M.build_request(request_prompt, provider_config, api_key)
  return {
    url = generate_url(provider_config),
    headers = {
      ["content-type"] = "application/json",
      -- The key goes in a header: a ?key= query parameter would put it on curl's command line.
      ["x-goog-api-key"] = api_key or "",
    },
    body = vim.json.encode({
      systemInstruction = { parts = { { text = request_prompt.system } } },
      contents = { { role = "user", parts = { { text = request_prompt.user } } } },
      generationConfig = {
        responseMimeType = "application/json",
        responseJsonSchema = request_prompt.schema,
        temperature = provider_config.temperature,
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
  local unusable_reason = unusable_reply_reason(reply)
  if unusable_reason then
    return nil, unusable_reason
  end
  local text = candidate_text(reply.candidates[1])
  if type(text) ~= "string" then
    return nil, "reply did not contain the suggestion list"
  end
  local decoded, payload = pcall(vim.json.decode, text, { luanil = { object = true, array = true } })
  if not decoded then
    return nil, "reply was not valid JSON"
  end
  return findings.from_payload(payload)
end

return M
