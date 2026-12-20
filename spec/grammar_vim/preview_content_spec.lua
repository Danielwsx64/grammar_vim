describe("grammar_vim.preview_content", function()
  describe("build()", function()
    it("shows the category, original text, fix and explanation", function()
      local preview_content = require("grammar_vim.preview_content")

      local content = preview_content.build({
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
        lines = { "Correctness", "Before: has", "After:  have", "Reason: Agreement." },
        highlights = { { row = 0, start_col = 0, end_col = 11, group = "GrammarVimVirtualTextCorrectness" } },
      }, content)
    end)

    it("says when there is no direct fix", function()
      local preview_content = require("grammar_vim.preview_content")

      local content = preview_content.build({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 9 },
          original = "It is so.",
          fix = "none",
          message = "Vague.",
        },
      })

      assert.same({
        lines = { "Clarity", "Before: It is so.", "After:  (no direct fix)", "Reason: Vague." },
        highlights = { { row = 0, start_col = 0, end_col = 7, group = "GrammarVimVirtualTextClarity" } },
      }, content)
    end)

    it("says when the fix deletes the text", function()
      local preview_content = require("grammar_vim.preview_content")

      local content = preview_content.build({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 12 },
          original = "really",
          fix = "delete",
          message = "Redundant.",
        },
      })

      assert.same({
        lines = { "Clarity", "Before: really", "After:  (delete)", "Reason: Redundant." },
        highlights = { { row = 0, start_col = 0, end_col = 7, group = "GrammarVimVirtualTextClarity" } },
      }, content)
    end)

    it("stacks overlapping suggestions by column with a blank line between them", function()
      local preview_content = require("grammar_vim.preview_content")

      local content = preview_content.build({
        {
          id = "2",
          category = "false_friend",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 12 },
          original = "actual",
          fix = "replace",
          replacement = "current",
          message = "False friend.",
        },
        {
          id = "1",
          category = "engagement",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 12 },
          original = "The actual",
          fix = "replace",
          replacement = "Today's",
          message = "Livelier.",
        },
      })

      assert.same({
        lines = {
          "Engagement",
          "Before: The actual",
          "After:  Today's",
          "Reason: Livelier.",
          "",
          "False friend",
          "Before: actual",
          "After:  current",
          "Reason: False friend.",
        },
        highlights = {
          { row = 0, start_col = 0, end_col = 10, group = "GrammarVimVirtualTextEngagement" },
          { row = 5, start_col = 0, end_col = 12, group = "GrammarVimVirtualTextFalseFriend" },
        },
      }, content)
    end)

    it("replaces control characters in the model's text", function()
      local preview_content = require("grammar_vim.preview_content")

      local content = preview_content.build({
        {
          id = "1",
          category = "delivery",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 3 },
          original = "a\tb",
          fix = "replace",
          replacement = "a\nb",
          message = "Line\none.\27",
        },
      })

      assert.same({ "Delivery", "Before: a b", "After:  a b", "Reason: Line one. " }, content.lines)
    end)
  end)
end)
