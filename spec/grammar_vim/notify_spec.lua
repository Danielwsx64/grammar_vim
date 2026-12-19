describe("grammar_vim.notify", function()
  local original_notify = vim.notify

  after_each(function()
    vim.notify = original_notify
  end)

  local cases = {
    { name = "error", level = vim.log.levels.ERROR },
    { name = "warn", level = vim.log.levels.WARN },
    { name = "info", level = vim.log.levels.INFO },
  }

  for _, case in ipairs(cases) do
    describe(case.name .. "()", function()
      it("sends the prefixed message with the plugin title", function()
        local calls = {}
        vim.notify = function(...)
          table.insert(calls, { ... })
        end

        require("grammar_vim.notify")[case.name]("something happened")

        assert.same({ { "[grammar_vim] something happened", case.level, { title = "grammar_vim" } } }, calls)
      end)
    end)
  end
end)
