local M = {}

---@type table<integer, integer>
local tokens = {}
---@type table<integer, vim.SystemObj>
local jobs = {}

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

return M
