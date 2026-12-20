local category = require("grammar_vim.category")

local FIX_KINDS = { "replace", "delete", "none" }

---@alias grammar_vim.FixKind "replace"|"delete"|"none"

---@class grammar_vim.Finding
---@field line integer 1-based, relative to the text that was sent
---@field original string Single-line fragment as the model quoted it
---@field fix grammar_vim.FixKind
---@field replacement string Empty unless `fix` is `"replace"`
---@field category grammar_vim.Category
---@field message string

local M = {}

M.FIX_KINDS = FIX_KINDS

---@type table<grammar_vim.FixKind, fun(item: table): boolean>
local FIX_CONSISTENCY = {
  replace = function(item)
    return item.replacement ~= "" and item.replacement ~= item.original
  end,
  delete = function()
    return true
  end,
  none = function()
    return true
  end,
}

---@param value any
---@return boolean
local function is_single_line_text(value)
  return type(value) == "string" and not value:find("\n", 1, true)
end

---@param value any
---@return boolean
local function is_positive_integer(value)
  return type(value) == "number" and value >= 1 and value % 1 == 0
end

---@param item any
---@return boolean
local function is_valid_item(item)
  return type(item) == "table"
    and is_positive_integer(item.line)
    and is_single_line_text(item.original)
    and item.original ~= ""
    and is_single_line_text(item.replacement)
    and FIX_CONSISTENCY[item.fix] ~= nil
    and FIX_CONSISTENCY[item.fix](item)
    and category.is_valid(item.category)
    and is_single_line_text(item.message)
    and vim.trim(item.message) ~= ""
end

---@param item table
---@return grammar_vim.Finding
local function to_finding(item)
  local replacement = ""
  if item.fix == "replace" then
    replacement = item.replacement
  end
  return {
    line = item.line,
    original = item.original,
    fix = item.fix,
    replacement = replacement,
    category = item.category,
    message = vim.trim(item.message),
  }
end

---Validates a decoded reply of the shape `{ suggestions = { ... } }`. Invalid items are dropped, never raised;
---a reply without the list is an error so that it is never mistaken for clean text.
---@param payload any
---@return grammar_vim.Finding[]|nil findings, string|nil err
function M.from_payload(payload)
  if type(payload) ~= "table" or not vim.islist(payload.suggestions) then
    return nil, "reply did not contain the suggestion list"
  end
  return vim.tbl_map(to_finding, vim.tbl_filter(is_valid_item, payload.suggestions))
end

---@param found grammar_vim.Finding[]
---@param categories grammar_vim.Category[]
---@return grammar_vim.Finding[]
function M.in_categories(found, categories)
  local enabled = {}
  for _, name in ipairs(categories) do
    enabled[name] = true
  end
  return vim.tbl_filter(function(finding)
    return enabled[finding.category] == true
  end, found)
end

return M
