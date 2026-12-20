describe("grammar_vim.status", function()
  before_each(function()
    package.loaded["grammar_vim.state"] = nil
    package.loaded["grammar_vim.status"] = nil
  end)

  describe("line()", function()
    it("is empty when no check is running", function()
      local status = require("grammar_vim.status")

      assert.are.equal("", status.line(1))
    end)

    it("names the provider of a single-chunk check", function()
      local state = require("grammar_vim.state")
      local status = require("grammar_vim.status")
      state.begin(1, "anthropic", 1)

      assert.are.equal("grammar: anthropic…", status.line(1))
    end)

    it("shows the chunk being checked", function()
      local state = require("grammar_vim.state")
      local status = require("grammar_vim.status")
      local token = state.begin(1, "ollama", 5)
      state.advance(1, token)

      assert.are.equal("grammar: ollama 2/5", status.line(1))
    end)
  end)

  describe("announce()", function()
    it("fires User GrammarVimStatus with the buffer", function()
      local status = require("grammar_vim.status")
      local received = {}
      local autocmd_id = vim.api.nvim_create_autocmd("User", {
        pattern = "GrammarVimStatus",
        callback = function(event)
          table.insert(received, event.data)
        end,
      })

      status.announce(7)
      vim.api.nvim_del_autocmd(autocmd_id)

      assert.same({ { bufnr = 7 } }, received)
    end)
  end)
end)
