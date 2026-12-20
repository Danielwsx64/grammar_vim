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
        {
          "[grammar_vim] unknown subcommand: fix (valid: apply, cancel, check, clear, dismiss, next, prev, preview)",
          vim.log.levels.ERROR,
          { title = "grammar_vim" },
        },
      }, calls)
    end)

    it("dispatches cancel and clear", function()
      local calls = {}
      package.loaded["grammar_vim"] = {
        cancel = function(...)
          table.insert(calls, { "cancel", ... })
        end,
        clear = function(...)
          table.insert(calls, { "clear", ... })
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "cancel" }, range = 0, line1 = 1, line2 = 1 })
      command.run({ fargs = { "clear" }, range = 0, line1 = 1, line2 = 1 })

      assert.same({ { "cancel" }, { "clear" } }, calls)
    end)

    it("dispatches next and prev", function()
      local calls = {}
      package.loaded["grammar_vim"] = {
        next = function(...)
          table.insert(calls, { "next", ... })
        end,
        prev = function(...)
          table.insert(calls, { "prev", ... })
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "next" }, range = 0, line1 = 1, line2 = 1 })
      command.run({ fargs = { "prev" }, range = 0, line1 = 1, line2 = 1 })

      assert.same({ { "next" }, { "prev" } }, calls)
    end)

    it("dispatches preview", function()
      local calls = {}
      package.loaded["grammar_vim"] = {
        preview = function(...)
          table.insert(calls, { "preview", ... })
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "preview" }, range = 0, line1 = 1, line2 = 1 })

      assert.same({ { "preview" } }, calls)
    end)

    it("dispatches apply and dismiss", function()
      local calls = {}
      package.loaded["grammar_vim"] = {
        apply = function(...)
          table.insert(calls, { "apply", ... })
        end,
        dismiss = function(...)
          table.insert(calls, { "dismiss", ... })
        end,
      }
      local command = require("grammar_vim.command")

      command.run({ fargs = { "apply" }, range = 0, line1 = 1, line2 = 1 })
      command.run({ fargs = { "dismiss" }, range = 0, line1 = 1, line2 = 1 })

      assert.same({ { "apply" }, { "dismiss" } }, calls)
    end)
  end)

  describe("complete()", function()
    it("completes subcommand names and nothing after them", function()
      local command = require("grammar_vim.command")

      assert.same({
        { "apply", "cancel", "check", "clear", "dismiss", "next", "prev", "preview" },
        { "check" },
        { "clear" },
        {},
        {},
      }, {
        command.complete("", "Grammar "),
        command.complete("ch", "Grammar ch"),
        command.complete("cl", "Grammar cl"),
        command.complete("x", "Grammar x"),
        command.complete("", "Grammar check "),
      })
    end)
  end)
end)
