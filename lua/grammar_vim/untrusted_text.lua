local M = {}

-- Model output is untrusted: a newline or escape sequence in it would split or garble what the plugin displays.

---Replaces every control character with a space, so the text fits on one line.
---@param text string
---@return string
function M.plain(text)
  return (text:gsub("%c", " "))
end

return M
