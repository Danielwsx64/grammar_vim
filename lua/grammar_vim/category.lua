local NAMES = { "correctness", "clarity", "engagement", "delivery", "false_friend", "fluency" }

local GROUP_SUFFIXES = {
  correctness = "Correctness",
  clarity = "Clarity",
  engagement = "Engagement",
  delivery = "Delivery",
  false_friend = "FalseFriend",
  fluency = "Fluency",
}

local LABELS = {
  correctness = "Correctness",
  clarity = "Clarity",
  engagement = "Engagement",
  delivery = "Delivery",
  false_friend = "False friend",
  fluency = "Fluency",
}

local PRIORITIES = {}
for index, name in ipairs(NAMES) do
  PRIORITIES[name] = index
end

---@alias grammar_vim.Category "correctness"|"clarity"|"engagement"|"delivery"|"false_friend"|"fluency"

local M = {}

---Ordered from the highest to the lowest priority.
---@return grammar_vim.Category[]
function M.names()
  return vim.deepcopy(NAMES)
end

---Keeps the known names in `names`, ordered by priority and without duplicates.
---@param names string[]
---@return grammar_vim.Category[]
function M.normalize(names)
  local wanted = {}
  for _, name in ipairs(names) do
    wanted[name] = true
  end
  return vim.tbl_filter(function(name)
    return wanted[name] == true
  end, NAMES)
end

---@param name any
---@return boolean
function M.is_valid(name)
  return GROUP_SUFFIXES[name] ~= nil
end

---@param name grammar_vim.Category
---@return integer priority 1 is the highest
function M.priority(name)
  return PRIORITIES[name]
end

---@param name grammar_vim.Category
---@return string
function M.highlight_group(name)
  return "GrammarVim" .. GROUP_SUFFIXES[name]
end

---@param name grammar_vim.Category
---@return string
function M.sign_highlight_group(name)
  return "GrammarVimSign" .. GROUP_SUFFIXES[name]
end

---@param name grammar_vim.Category
---@return string
function M.virtual_text_highlight_group(name)
  return "GrammarVimVirtualText" .. GROUP_SUFFIXES[name]
end

---@param name grammar_vim.Category
---@return string
function M.label(name)
  return LABELS[name]
end

return M
