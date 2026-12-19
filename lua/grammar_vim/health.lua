local api_key = require("grammar_vim.api_key")
local config = require("grammar_vim.config")

local M = {}

local function check_neovim()
  if vim.fn.has("nvim-0.11") == 1 then
    vim.health.ok("Neovim >= 0.11")
    return
  end
  vim.health.error("Neovim >= 0.11 is required")
end

local function check_curl()
  if vim.fn.executable("curl") == 1 then
    vim.health.ok("curl found")
    return
  end
  vim.health.error("curl not found on $PATH", { "Install curl; every provider request goes through it" })
end

---@param config_error string|nil
local function check_configuration(config_error)
  if not config_error then
    vim.health.ok("configuration is valid")
    return
  end
  vim.health.error("invalid configuration: " .. config_error, {
    "Fix the option in setup() or vim.g.grammar_vim; the defaults or the last valid configuration stay in use",
  })
end

---@param name string
---@param provider grammar_vim.InternalProviderConfig
local function check_provider(name, provider)
  vim.health.ok(
    string.format(
      "provider %s (adapter %s, model %s, base_url %s)",
      name,
      provider.adapter,
      provider.model,
      provider.base_url
    )
  )
end

---@param name string
---@param provider grammar_vim.InternalProviderConfig
local function check_api_key(name, provider)
  if not api_key.is_required(provider) then
    vim.health.ok(name .. " needs no API key")
    return
  end
  local _, err = api_key.resolve_now(provider)
  if err then
    vim.health.warn("API key for " .. name .. " could not be resolved: " .. err, {
      "Export the environment variable named by api_key_env, or set api_key_cmd to a command that prints the key",
    })
    return
  end
  vim.health.ok("API key for " .. name .. " resolved from " .. api_key.describe_source(provider))
end

local function check_telescope()
  if pcall(require, "telescope") then
    vim.health.ok("telescope.nvim found")
    return
  end
  vim.health.warn("telescope.nvim not installed; the suggestion list falls back to vim.ui.select")
end

function M.check()
  vim.health.start("grammar_vim")
  check_neovim()
  check_curl()
  local active_config, config_error = config.get()
  check_configuration(config_error)
  local provider = active_config.providers[active_config.provider]
  check_provider(active_config.provider, provider)
  check_api_key(active_config.provider, provider)
  check_telescope()
end

return M
