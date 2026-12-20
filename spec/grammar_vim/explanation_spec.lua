describe("grammar_vim.explanation", function()
  describe("chunks()", function()
    it("puts the fix before the explanation", function()
      local explanation = require("grammar_vim.explanation")

      local chunks = explanation.chunks({
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 10 },
          original = "recieved",
          fix = "replace",
          replacement = "received",
          message = "Spelling.",
        },
      })

      assert.same({ { "Correctness: received — Spelling.", "GrammarVimVirtualTextCorrectness" } }, chunks)
    end)

    it("shows only the explanation when there is no fix", function()
      local explanation = require("grammar_vim.explanation")

      local chunks = explanation.chunks({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 4 },
          original = "Thus",
          fix = "none",
          message = "Unclear link.",
        },
      })

      assert.same({ { "Clarity: Unclear link.", "GrammarVimVirtualTextClarity" } }, chunks)
    end)

    it("marks a deletion as the fix", function()
      local explanation = require("grammar_vim.explanation")

      local chunks = explanation.chunks({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 12 },
          original = "really",
          fix = "delete",
          message = "Redundant.",
        },
      })

      assert.same({ { "Clarity: (delete) — Redundant.", "GrammarVimVirtualTextClarity" } }, chunks)
    end)

    it("replaces control characters in the fix and the explanation", function()
      local explanation = require("grammar_vim.explanation")

      local chunks = explanation.chunks({
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "ha\tve",
          message = "Verb\tagreement\r.",
        },
      })

      assert.same({ { "Correctness: ha ve — Verb agreement .", "GrammarVimVirtualTextCorrectness" } }, chunks)
    end)

    it("orders suggestions by column with a gap between them", function()
      local explanation = require("grammar_vim.explanation")

      local chunks = explanation.chunks({
        {
          id = "2",
          category = "engagement",
          range = { start_row = 0, start_col = 8, end_row = 0, end_col = 16 },
          original = "very big",
          fix = "none",
          message = "Vague.",
        },
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
      })

      assert.same({
        { "Correctness: have — Agreement.", "GrammarVimVirtualTextCorrectness" },
        { "  " },
        { "Engagement: Vague.", "GrammarVimVirtualTextEngagement" },
      }, chunks)
    end)
  end)
end)
