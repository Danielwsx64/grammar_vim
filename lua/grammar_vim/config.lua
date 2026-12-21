local category = require("grammar_vim.category")

local ADAPTERS = { anthropic = true, gemini = true, openai = true, ollama = true }

local OPTION_TYPES = {
  provider = "string",
  providers = "table",
  styles = "table",
  style = "string",
  language = "string",
  categories = "table",
  filetypes = "table",
  virtual_text = { "string", "boolean" },
  preview = { "string", "boolean" },
  wrap = "boolean",
  timeout = "number",
  chunk_size = "number",
}

local PROVIDER_FIELD_TYPES = {
  adapter = "string",
  model = "string",
  base_url = "string",
  api_version = "string",
  num_ctx = "number",
  temperature = "number",
  api_key_env = { "string", "boolean" },
  api_key_cmd = "table",
}

local REQUIRED_PROVIDER_FIELDS = { "adapter", "model", "base_url" }

local VIRTUAL_TEXT_MODES = { cursor = true, always = true }

local PREVIEW_MODES = { cursor = true }

local LOCAL_HOSTS = { localhost = true, ["127.0.0.1"] = true, ["[::1]"] = true }

---@alias grammar_vim.VirtualTextMode "cursor"|"always"|false

---@alias grammar_vim.PreviewMode "cursor"|false

---@alias grammar_vim.Adapter "anthropic"|"gemini"|"openai"|"ollama"

---@class grammar_vim.ProviderConfig
---@field adapter? grammar_vim.Adapter Request format; defaults to the entry name for built-in providers
---@field model? string
---@field base_url? string
---@field api_version? string API version sent to the provider; each adapter has a default
---@field num_ctx? integer Context window in tokens (ollama only)
---@field temperature? number Sampling temperature; unset keeps the provider default, which some models require
---@field api_key_env? string|false Environment variable holding the key; `false` disables it
---@field api_key_cmd? string[] Command whose stdout is the key; wins over `api_key_env`

---@class grammar_vim.InternalProviderConfig
---@field adapter grammar_vim.Adapter
---@field model string
---@field base_url string
---@field api_version? string
---@field num_ctx? integer
---@field temperature? number
---@field api_key_env? string|false
---@field api_key_cmd? string[]

---@class grammar_vim.Config
---@field provider? string
---@field providers? table<string, grammar_vim.ProviderConfig>
---@field styles? table<string, string>
---@field style? string
---@field language? string
---@field categories? grammar_vim.Category[]
---@field filetypes? string[]
---@field virtual_text? grammar_vim.VirtualTextMode Where each suggestion's category, fix and explanation are shown
---@field preview? grammar_vim.PreviewMode When the preview float opens without `:Grammar preview`
---@field wrap? boolean
---@field timeout? integer Milliseconds
---@field chunk_size? integer Most characters sent per request; longer text is split at paragraphs

---@class grammar_vim.InternalConfig
---@field provider string
---@field providers table<string, grammar_vim.InternalProviderConfig>
---@field styles table<string, string>
---@field style string
---@field language string
---@field categories grammar_vim.Category[]
---@field filetypes string[]
---@field virtual_text grammar_vim.VirtualTextMode
---@field preview grammar_vim.PreviewMode
---@field wrap boolean
---@field timeout integer
---@field chunk_size integer

local M = {}

---@type grammar_vim.InternalConfig|nil
local current_config
---@type string|nil
local current_error

---@return grammar_vim.InternalConfig
local function default_config()
  return {
    provider = "anthropic",
    providers = {
      anthropic = {
        adapter = "anthropic",
        model = "claude-sonnet-5-5",
        base_url = "https://api.anthropic.com",
        api_key_env = "ANTHROPIC_API_KEY",
      },
      gemini = {
        adapter = "gemini",
        model = "gemini-3.5-flash-lite",
        base_url = "https://generativelanguage.googleapis.com",
        api_key_env = "GEMINI_API_KEY",
      },
      openai = {
        adapter = "openai",
        model = "gpt-5-mini",
        base_url = "https://api.openai.com/v1",
        api_key_env = "OPENAI_API_KEY",
      },
      ollama = {
        adapter = "ollama",
        model = "llama3.1",
        base_url = "http://localhost:11434",
        temperature = 0,
      },
    },
    styles = {
      professional = "Professional writing for colleagues and clients: polite, precise and formal, without slang.",
      natural = "Natural everyday writing: friendly and clear, as a fluent native speaker would write it.",
      technical = "Technical writing for engineers: precise, concise and unambiguous, keeping domain terms intact.",
    },
    style = "natural",
    language = "en-US",
    categories = category.names(),
    filetypes = {},
    virtual_text = "cursor",
    preview = false,
    wrap = true,
    timeout = 30000,
    chunk_size = 6000,
  }
end

---@param name string
---@param value any
---@param expected_type string|string[]
---@return true|nil, string|nil
local function check_type(name, value, expected_type)
  local ok, err = pcall(vim.validate, name, value, expected_type)
  if ok then
    return true
  end
  return nil, (tostring(err):gsub("^[^:]+:%d+: ", ""))
end

---@param name string
---@param value table
---@return true|nil, string|nil
local function check_string_list(name, value)
  if not vim.islist(value) then
    return nil, name .. ": expected a list of strings"
  end
  for index, item in ipairs(value) do
    local ok, err = check_type(name .. "[" .. index .. "]", item, "string")
    if not ok then
      return nil, err
    end
  end
  return true
end

---Rejects list entries in tables that expect named fields; they also break `vim.spairs` sorting.
---@param name string
---@param value table
---@return true|nil, string|nil
local function check_named_fields(name, value)
  for key in pairs(value) do
    if type(key) ~= "string" then
      return nil, name .. ": expected named fields, got a list entry"
    end
  end
  return true
end

---@param value table
---@return true|nil, string|nil
local function check_categories(value)
  local ok, err = check_string_list("categories", value)
  if not ok then
    return nil, err
  end
  if #value == 0 then
    return nil, "categories: expected at least one category"
  end
  for _, name in ipairs(value) do
    if not category.is_valid(name) then
      return nil, "categories: unknown category " .. name .. " (valid: " .. table.concat(category.names(), ", ") .. ")"
    end
  end
  return true
end

---@param value string|boolean
---@return true|nil, string|nil
local function check_virtual_text(value)
  if value == false or VIRTUAL_TEXT_MODES[value] then
    return true
  end
  return nil, 'virtual_text must be "cursor", "always" or false'
end

---@param value string|boolean
---@return true|nil, string|nil
local function check_preview(value)
  if value == false or PREVIEW_MODES[value] then
    return true
  end
  return nil, 'preview must be "cursor" or false'
end

---@param name string
---@param unit string
---@return fun(value: number): true|nil, string|nil
local function positive_integer_check(name, unit)
  return function(value)
    if value <= 0 or value % 1 ~= 0 then
      return nil, name .. ": expected a positive integer of " .. unit
    end
    return true
  end
end

---@param value table
---@return true|nil, string|nil
local function check_styles(value)
  local ok, err = check_named_fields("styles", value)
  if not ok then
    return nil, err
  end
  for name, instruction in vim.spairs(value) do
    ok, err = check_type("styles." .. name, instruction, "string")
    if not ok then
      return nil, err
    end
    if vim.trim(instruction) == "" then
      return nil, "styles." .. name .. ": expected a non-empty instruction"
    end
  end
  return true
end

---@param url string
---@return boolean
local function is_local_http_url(url)
  local authority = url:match("^http://([^/]+)")
  if not authority then
    return false
  end
  local host = authority:match("^(%[.-%])") or authority:match("^([^:]+)")
  return LOCAL_HOSTS[host] == true
end

---@param prefix string
---@param url string
---@return true|nil, string|nil
local function check_base_url(prefix, url)
  if url:match("^https://.+") or is_local_http_url(url) then
    return true
  end
  return nil, prefix .. ".base_url must use https:// (http:// is allowed only for localhost)"
end

---@type table<string, fun(prefix: string, value: any): true|nil, string|nil>
local PROVIDER_FIELD_CHECKS = {
  adapter = function(prefix, value)
    if ADAPTERS[value] then
      return true
    end
    return nil, prefix .. ".adapter must be one of: anthropic, gemini, openai, ollama"
  end,
  base_url = check_base_url,
  -- Some adapters put the model in the URL path, where "?", "#" or ".." would change the endpoint.
  model = function(prefix, value)
    if value:match("^[%w%.%-_:/]+$") and not value:find("..", 1, true) then
      return true
    end
    return nil, prefix .. ".model must contain only letters, digits, dots, dashes, underscores, colons and slashes"
  end,
  -- The version lands in a request header or URL path, so only plain version tokens are allowed.
  api_version = function(prefix, value)
    if value:match("^[%w%.%-_]+$") then
      return true
    end
    return nil, prefix .. ".api_version must contain only letters, digits, dots, dashes and underscores"
  end,
  num_ctx = function(prefix, value)
    if value >= 1 and value % 1 == 0 then
      return true
    end
    return nil, prefix .. ".num_ctx must be a positive integer"
  end,
  temperature = function(prefix, value)
    if value >= 0 and value <= 2 then
      return true
    end
    return nil, prefix .. ".temperature must be between 0 and 2"
  end,
  api_key_env = function(prefix, value)
    if value == true then
      return nil, prefix .. ".api_key_env must be a variable name or false"
    end
    return true
  end,
  api_key_cmd = function(prefix, value)
    if #value == 0 then
      return nil, prefix .. ".api_key_cmd must be a non-empty list of strings"
    end
    return check_string_list(prefix .. ".api_key_cmd", value)
  end,
}

---@param prefix string
---@param field string
---@param value any
---@return true|nil, string|nil
local function check_provider_field(prefix, field, value)
  if field == "api_key" then
    return nil, prefix .. ".api_key is not supported; use api_key_env or api_key_cmd"
  end
  local expected_type = PROVIDER_FIELD_TYPES[field]
  if not expected_type then
    return nil, "unknown option: " .. prefix .. "." .. tostring(field)
  end
  local ok, err = check_type(prefix .. "." .. field, value, expected_type)
  if not ok then
    return nil, err
  end
  local field_check = PROVIDER_FIELD_CHECKS[field]
  if not field_check then
    return true
  end
  return field_check(prefix, value)
end

---@param name string
---@param entry any
---@return true|nil, string|nil
local function check_provider_entry(name, entry)
  local prefix = "providers." .. name
  local ok, err = check_type(prefix, entry, "table")
  if not ok then
    return nil, err
  end
  ok, err = check_named_fields(prefix, entry)
  if not ok then
    return nil, err
  end
  for field, value in vim.spairs(entry) do
    ok, err = check_provider_field(prefix, field, value)
    if not ok then
      return nil, err
    end
  end
  return true
end

---@param value table
---@return true|nil, string|nil
local function check_providers(value)
  local ok, err = check_named_fields("providers", value)
  if not ok then
    return nil, err
  end
  for name, entry in vim.spairs(value) do
    ok, err = check_provider_entry(name, entry)
    if not ok then
      return nil, err
    end
  end
  return true
end

---@type table<string, fun(value: any): true|nil, string|nil>
local OPTION_CHECKS = {
  providers = check_providers,
  styles = check_styles,
  categories = check_categories,
  filetypes = function(value)
    return check_string_list("filetypes", value)
  end,
  timeout = positive_integer_check("timeout", "milliseconds"),
  chunk_size = positive_integer_check("chunk_size", "characters"),
  virtual_text = check_virtual_text,
  preview = check_preview,
}

---@param name string
---@param value any
---@return true|nil, string|nil
local function check_option(name, value)
  local expected_type = OPTION_TYPES[name]
  if not expected_type then
    return nil, "unknown option: " .. tostring(name)
  end
  local ok, err = check_type(name, value, expected_type)
  if not ok then
    return nil, err
  end
  local option_check = OPTION_CHECKS[name]
  if not option_check then
    return true
  end
  return option_check(value)
end

---@param source string
---@param opts any
---@return true|nil, string|nil
local function check_user_options(source, opts)
  if opts == nil then
    return true
  end
  local ok, err = check_type(source, opts, "table")
  if not ok then
    return nil, err
  end
  ok, err = check_named_fields(source, opts)
  if not ok then
    return nil, err
  end
  for name, value in vim.spairs(opts) do
    ok, err = check_option(name, value)
    if not ok then
      return nil, err
    end
  end
  return true
end

---@param name string
---@param entry table
---@return true|nil, string|nil
local function check_complete_provider(name, entry)
  for _, field in ipairs(REQUIRED_PROVIDER_FIELDS) do
    if entry[field] == nil then
      return nil, "providers." .. name .. "." .. field .. " is required"
    end
  end
  return true
end

---@param config grammar_vim.InternalConfig
---@return true|nil, string|nil
local function check_resolved(config)
  for name, entry in vim.spairs(config.providers) do
    local ok, err = check_complete_provider(name, entry)
    if not ok then
      return nil, err
    end
  end
  if not config.providers[config.provider] then
    return nil, "provider " .. config.provider .. " is not defined in providers"
  end
  if not config.styles[config.style] then
    return nil, "style " .. config.style .. " is not defined in styles"
  end
  return true
end

---Merges top-level options and provider fields shallowly so user lists replace defaults instead of merging by index.
---@param base grammar_vim.InternalConfig
---@param override grammar_vim.Config|nil
---@return grammar_vim.InternalConfig
local function merge(base, override)
  override = override or {}
  local merged = vim.tbl_extend("force", base, override)
  merged.styles = vim.tbl_extend("force", base.styles, override.styles or {})
  merged.providers = vim.deepcopy(base.providers)
  for name, entry in pairs(override.providers or {}) do
    merged.providers[name] = vim.tbl_extend("force", merged.providers[name] or {}, entry) --[[@as grammar_vim.InternalProviderConfig]]
  end
  return vim.deepcopy(merged) --[[@as grammar_vim.InternalConfig]]
end

---@return grammar_vim.InternalConfig
local function fallback_config()
  if current_config then
    return current_config
  end
  return M.resolve(vim.g.grammar_vim, nil) or default_config()
end

---Resolves defaults, then `global_opts` (`vim.g.grammar_vim`), then `setup_opts`. Pure.
---@param global_opts grammar_vim.Config|nil
---@param setup_opts grammar_vim.Config|nil
---@return grammar_vim.InternalConfig|nil config, string|nil err
function M.resolve(global_opts, setup_opts)
  local ok, err = check_user_options("vim.g.grammar_vim", global_opts)
  if not ok then
    return nil, err
  end
  ok, err = check_user_options("setup()", setup_opts)
  if not ok then
    return nil, err
  end
  local config = merge(merge(default_config(), global_opts), setup_opts)
  ok, err = check_resolved(config)
  if not ok then
    return nil, err
  end
  return config
end

---Resolves and stores the config. On error the previously stored config stays active; on the first call the
---fallback is `vim.g.grammar_vim` alone, then the defaults.
---@param setup_opts grammar_vim.Config|nil
---@return true|nil ok, string|nil err
function M.apply(setup_opts)
  local config, err = M.resolve(vim.g.grammar_vim, setup_opts)
  current_error = err
  if not config then
    current_config = fallback_config()
    return nil, err
  end
  current_config = config
  return true
end

---Returns the active config, resolving `vim.g.grammar_vim` on first use when `setup()` was never called.
---`err` is set when the user's config was rejected and the defaults (or the last valid config) are in use.
---@return grammar_vim.InternalConfig config, string|nil err
function M.get()
  if not current_config then
    M.apply(nil)
  end
  return vim.deepcopy(current_config or default_config()), current_error
end

return M
