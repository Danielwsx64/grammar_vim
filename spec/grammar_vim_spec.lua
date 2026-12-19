describe("grammar_vim", function()
  describe("setup()", function()
    it("merges user options over vim.g.grammar_vim", function()
      vim.g.grammar_vim = { provider = "gemini", language = "en" }
      local grammar_vim = require("grammar_vim")

      grammar_vim.setup({ provider = "anthropic" })

      assert.same({ provider = "anthropic", language = "en" }, grammar_vim.options)
      vim.g.grammar_vim = nil
    end)
  end)
end)
