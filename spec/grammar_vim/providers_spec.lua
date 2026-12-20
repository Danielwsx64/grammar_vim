describe("grammar_vim.providers", function()
  describe("get()", function()
    it("loads every built-in adapter", function()
      local providers = require("grammar_vim.providers")

      assert.same({
        { require("grammar_vim.providers.anthropic") },
        { require("grammar_vim.providers.gemini") },
        { require("grammar_vim.providers.ollama") },
        { require("grammar_vim.providers.openai") },
      }, {
        { providers.get("anthropic") },
        { providers.get("gemini") },
        { providers.get("ollama") },
        { providers.get("openai") },
      })
    end)

    it("reports an unknown adapter", function()
      local providers = require("grammar_vim.providers")

      assert.same({ nil, "unknown adapter cohere" }, { providers.get("cohere") })
    end)
  end)
end)
