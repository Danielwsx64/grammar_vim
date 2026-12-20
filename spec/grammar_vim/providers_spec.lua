describe("grammar_vim.providers", function()
  describe("get()", function()
    it("loads the anthropic and gemini adapters", function()
      local providers = require("grammar_vim.providers")

      assert.same(
        { { require("grammar_vim.providers.anthropic") }, { require("grammar_vim.providers.gemini") } },
        { { providers.get("anthropic") }, { providers.get("gemini") } }
      )
    end)

    it("reports adapters that are not available yet", function()
      local providers = require("grammar_vim.providers")

      assert.same(
        { nil, "adapter openai is not available yet; use the anthropic or gemini adapter" },
        { providers.get("openai") }
      )
    end)
  end)
end)
