describe("grammar_vim.command", function()
  local original_notify = vim.notify

  after_each(function()
    vim.notify = original_notify
    package.loaded["grammar_vim"] = nil
  end)

  describe("run()", function()
    it("dispatches check to the public API", function()
      local checked = 0
      package.loaded["grammar_vim"] = {
        check = function()
          checked = checked + 1
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "check" } })

      assert.are.equal(1, checked)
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
