local M = {}

---@type table<integer, integer>
local tokens = {}
---@type table<integer, vim.SystemObj>
local jobs = {}
---@type table<integer, table<integer, grammar_vim.Suggestion>>
local suggestions = {}
---@type table<integer, integer>
local hint_ids = {}

---Starts a new check on the buffer: stops the job of the previous one and makes its results stale.
---@param bufnr integer
---@return integer token
function M.begin(bufnr)
  local previous_job = jobs[bufnr]
  jobs[bufnr] = nil
  if previous_job then
    previous_job:kill(15)
  end
  tokens[bufnr] = (tokens[bufnr] or 0) + 1
  return tokens[bufnr]
end

---@param bufnr integer
---@param token integer
---@return boolean
function M.is_current(bufnr, token)
  return tokens[bufnr] == token
end

---Remembers the process the current check is waiting on, so the next check can stop it.
---@param bufnr integer
---@param token integer
---@param job vim.SystemObj|nil
function M.track(bufnr, token, job)
  if not M.is_current(bufnr, token) then
    return
  end
  jobs[bufnr] = job
end

---@param bufnr integer
---@param extmark_id integer
---@param suggestion grammar_vim.Suggestion
function M.remember(bufnr, extmark_id, suggestion)
  suggestions[bufnr] = suggestions[bufnr] or {}
  suggestions[bufnr][extmark_id] = suggestion
end

---@param bufnr integer
---@param extmark_id integer
---@return grammar_vim.Suggestion|nil
function M.suggestion_for(bufnr, extmark_id)
  return (suggestions[bufnr] or {})[extmark_id]
end

---@param bufnr integer
---@return integer[] extmark_ids Ascending
function M.extmark_ids(bufnr)
  local ids = vim.tbl_keys(suggestions[bufnr] or {})
  table.sort(ids)
  return ids
end

---@param bufnr integer
---@param extmark_id integer
function M.forget_extmark(bufnr, extmark_id)
  if not suggestions[bufnr] then
    return
  end
  suggestions[bufnr][extmark_id] = nil
end

---@param bufnr integer
---@return integer|nil
function M.hint_id(bufnr)
  return hint_ids[bufnr]
end

---@param bufnr integer
---@param extmark_id integer|nil
function M.set_hint_id(bufnr, extmark_id)
  hint_ids[bufnr] = extmark_id
end

---Drops everything known about the buffer and stops its running check.
---@param bufnr integer
function M.forget(bufnr)
  local job = jobs[bufnr]
  jobs[bufnr] = nil
  tokens[bufnr] = nil
  suggestions[bufnr] = nil
  hint_ids[bufnr] = nil
  if job then
    job:kill(15)
  end
end

return M
