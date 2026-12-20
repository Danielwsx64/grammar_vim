describe("grammar_vim.command", function()
  local original_notify = vim.notify

  after_each(function()
    vim.notify = original_notify
    package.loaded["grammar_vim"] = nil
  end)

  describe("run()", function()
    it("dispatches check with the command range", function()
      local calls = {}
      package.loaded["grammar_vim"] = {
        check = function(opts)
          table.insert(calls, opts)
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "check" }, range = 0, line1 = 1, line2 = 1 })
      command.run({ fargs = { "check" }, range = 2, line1 = 3, line2 = 7 })

      assert.same({ {}, { line_range = { line1 = 3, line2 = 7 } } }, calls)
    end)

    it("lists the valid subcommands for an unknown one", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local command = require("grammar_vim.command")

      command.run({ fargs = { "fix" } })

      assert.same({
        { "[grammar_vim] unknown subcommand: fix (valid: check)", vim.log.levels.ERROR, { title = "grammar_vim" } },
      }, calls)
    end)
  end)

  describe("complete()", function()
    it("completes subcommand names and nothing after them", function()
      local command = require("grammar_vim.command")

      assert.same({ { "check" }, { "check" }, {}, {} }, {
        command.complete("", "Grammar "),
        command.complete("ch", "Grammar ch"),
        command.complete("x", "Grammar x"),
        command.complete("", "Grammar check "),
      })
    end)
  end)
end)
