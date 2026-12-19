describe("grammar_vim", function()
  local original_notify = vim.notify

  before_each(function()
    package.loaded["grammar_vim"] = nil
    package.loaded["grammar_vim.config"] = nil
    vim.g.grammar_vim = nil
  end)

  after_each(function()
    vim.notify = original_notify
    vim.g.grammar_vim = nil
  end)

  describe("setup()", function()
    it("merges options over vim.g.grammar_vim", function()
      vim.g.grammar_vim = { provider = "gemini", language = "en-GB" }
      local grammar_vim = require("grammar_vim")
      local config = require("grammar_vim.config")
      local expected = config.resolve({ language = "en-GB" }, { provider = "openai" })

      grammar_vim.setup({ provider = "openai" })

      assert.same({ expected, nil }, { config.get() })
    end)

    it("reports invalid options once and keeps vim.g.grammar_vim", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      vim.g.grammar_vim = { style = "technical" }
      local grammar_vim = require("grammar_vim")
      local config = require("grammar_vim.config")
      local expected = config.resolve({ style = "technical" }, nil)

      grammar_vim.setup({ colour = "red", wrap = "yes" })

      assert.same({
        { { "[grammar_vim] unknown option: colour", vim.log.levels.ERROR, { title = "grammar_vim" } } },
        { expected, "unknown option: colour" },
      }, { calls, { config.get() } })
    end)

    it("reports a non-table argument without raising", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")

      grammar_vim.setup("anthropic")

      assert.same(
        { { "[grammar_vim] setup(): expected table, got string", vim.log.levels.ERROR, { title = "grammar_vim" } } },
        calls
      )
    end)
  end)
end)
