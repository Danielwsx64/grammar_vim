local NAMES = { "correctness", "clarity", "engagement", "delivery", "false_friend" }

local GROUP_SUFFIXES = {
  correctness = "Correctness",
  clarity = "Clarity",
  engagement = "Engagement",
  delivery = "Delivery",
  false_friend = "FalseFriend",
}

local PRIORITIES = {}
for index, name in ipairs(NAMES) do
  PRIORITIES[name] = index
end

---@alias grammar_vim.Category "correctness"|"clarity"|"engagement"|"delivery"|"false_friend"

local M = {}

---Ordered from the highest to the lowest priority.
---@return grammar_vim.Category[]
function M.names()
  return vim.deepcopy(NAMES)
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

return M
