local M = {}

---@param filetype string
---@param allowed string[] Empty allows every filetype
---@return boolean
function M.is_allowed(filetype, allowed)
  return #allowed == 0 or vim.list_contains(allowed, filetype)
end

---@param filetype string
---@param allowed string[]
---@return string|nil err Why the buffer may not be checked
function M.refusal(filetype, allowed)
  if M.is_allowed(filetype, allowed) then
    return nil
  end
  if filetype == "" then
    return "buffers without a filetype are not in filetypes"
  end
  return "filetype " .. filetype .. " is not in filetypes"
end

return M
