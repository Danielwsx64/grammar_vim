local ADAPTER_MODULES = {
  anthropic = "grammar_vim.providers.anthropic",
  gemini = "grammar_vim.providers.gemini",
  ollama = "grammar_vim.providers.ollama",
  openai = "grammar_vim.providers.openai",
}

---@class grammar_vim.Provider
---@field build_request fun(prompt: grammar_vim.Prompt, provider_config: grammar_vim.InternalProviderConfig, api_key: string|nil): grammar_vim.HttpRequest
---@field parse_response fun(status: integer, body: string): grammar_vim.Finding[]|nil, string|nil

local M = {}

---@param adapter grammar_vim.Adapter
---@return grammar_vim.Provider|nil provider, string|nil err
function M.get(adapter)
  local module_name = ADAPTER_MODULES[adapter]
  if not module_name then
    return nil, "unknown adapter " .. tostring(adapter)
  end
  return require(module_name)
end

return M
