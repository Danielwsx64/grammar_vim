---@class grammar_vim.CheckProgress
---@field provider_name string
---@field done integer Chunks whose reply has been shown
---@field total integer

local M = {}

---@type table<integer, integer>
local tokens = {}
---@type table<integer, vim.SystemObj>
local jobs = {}
---@type table<integer, grammar_vim.CheckProgress>
local progresses = {}
---@type table<integer, table<integer, grammar_vim.Suggestion>>
local suggestions = {}
---@type table<integer, integer>
local hint_ids = {}

---@param bufnr integer
local function stop_job(bufnr)
  local job = jobs[bufnr]
  jobs[bufnr] = nil
  if job then
    job:kill(15)
  end
end

---Starts a new check on the buffer: stops the job of the previous one and makes its results stale.
---@param bufnr integer
---@param provider_name string
---@param total integer Number of chunks the check sends
---@return integer token
function M.begin(bufnr, provider_name, total)
  stop_job(bufnr)
  tokens[bufnr] = (tokens[bufnr] or 0) + 1
  progresses[bufnr] = { provider_name = provider_name, done = 0, total = total }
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

---Counts one more chunk of the current check as shown.
---@param bufnr integer
---@param token integer
function M.advance(bufnr, token)
  if not M.is_current(bufnr, token) or not progresses[bufnr] then
    return
  end
  progresses[bufnr].done = progresses[bufnr].done + 1
end

---Marks the current check as no longer running; its token stays current.
---@param bufnr integer
---@param token integer
function M.finish(bufnr, token)
  if not M.is_current(bufnr, token) then
    return
  end
  jobs[bufnr] = nil
  progresses[bufnr] = nil
end

---Stops the running check and makes its token stale, so none of its callbacks act any more.
---@param bufnr integer
---@return boolean cancelled False when no check was running
function M.cancel(bufnr)
  if not progresses[bufnr] then
    return false
  end
  stop_job(bufnr)
  progresses[bufnr] = nil
  tokens[bufnr] = tokens[bufnr] + 1
  return true
end

---@param bufnr integer
---@return grammar_vim.CheckProgress|nil progress A copy; nil when no check is running
function M.progress(bufnr)
  return vim.deepcopy(progresses[bufnr])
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
  stop_job(bufnr)
  -- An unloaded buffer keeps its number, so a reused token could let a late callback act on the next check.
  tokens[bufnr] = (tokens[bufnr] or 0) + 1
  progresses[bufnr] = nil
  suggestions[bufnr] = nil
  hint_ids[bufnr] = nil
end

return M
