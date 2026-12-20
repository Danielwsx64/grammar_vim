local notify = require("grammar_vim.notify")

---@class grammar_vim.Subcommand
---@field impl fun(args: string[], opts: vim.api.keyset.create_user_command.command_args)
---@field complete? fun(arg_lead: string): string[]

---@param opts vim.api.keyset.create_user_command.command_args
---@return grammar_vim.LineRange|nil
local function command_line_range(opts)
  if opts.range == 0 then
    return nil
  end
  return { line1 = opts.line1, line2 = opts.line2 }
end

---@type table<string, grammar_vim.Subcommand>
local SUBCOMMANDS = {
  check = {
    impl = function(_args, opts)
      require("grammar_vim").check({ line_range = command_line_range(opts) })
    end,
  },
  cancel = {
    impl = function()
      require("grammar_vim").cancel()
    end,
  },
  clear = {
    impl = function()
      require("grammar_vim").clear()
    end,
  },
  next = {
    impl = function()
      require("grammar_vim").next()
    end,
  },
  prev = {
    impl = function()
      require("grammar_vim").prev()
    end,
  },
  preview = {
    impl = function()
      require("grammar_vim").preview()
    end,
  },
  apply = {
    impl = function()
      require("grammar_vim").apply()
    end,
  },
  dismiss = {
    impl = function()
      require("grammar_vim").dismiss()
    end,
  },
}

local M = {}

---@return string[]
local function subcommand_names()
  return vim.tbl_keys(SUBCOMMANDS)
end

---Handler of `:Grammar`.
---@param opts vim.api.keyset.create_user_command.command_args
function M.run(opts)
  local name = opts.fargs[1]
  local subcommand = SUBCOMMANDS[name]
  if not subcommand then
    local valid = subcommand_names()
    table.sort(valid)
    notify.error("unknown subcommand: " .. tostring(name) .. " (valid: " .. table.concat(valid, ", ") .. ")")
    return
  end
  subcommand.impl(vim.list_slice(opts.fargs, 2), opts)
end

---Completion of `:Grammar`: subcommand names first, then the subcommand's own arguments.
---@param arg_lead string
---@param cmdline string
---@return string[]
function M.complete(arg_lead, cmdline)
  local name, rest = cmdline:match("Grammar!?%s+(%S+)%s+(.*)$")
  if name then
    local subcommand = SUBCOMMANDS[name]
    return subcommand and subcommand.complete and subcommand.complete(rest) or {}
  end
  local matches = vim.tbl_filter(function(candidate)
    return vim.startswith(candidate, arg_lead)
  end, subcommand_names())
  table.sort(matches)
  return matches
end

return M
