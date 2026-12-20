describe("grammar_vim.anchor", function()
  describe("locate()", function()
    it("computes byte ranges, sorts by position and numbers the ids", function()
      local anchor = require("grammar_vim.anchor")

      local suggestions = anchor.locate({
        {
          line = 2,
          original = "are",
          fix = "replace",
          replacement = "is",
          category = "correctness",
          message = "Agreement.",
        },
        { line = 1, original = "has", fix = "none", replacement = "", category = "clarity", message = "Wordy." },
      }, { "I has a cat.", "It are nice." }, 0)

      assert.same({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "none",
          message = "Wordy.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 3, end_row = 1, end_col = 6 },
          original = "are",
          fix = "replace",
          replacement = "is",
          message = "Agreement.",
        },
      }, suggestions)
    end)

    it("keeps no replacement for a deletion", function()
      local anchor = require("grammar_vim.anchor")

      local suggestions = anchor.locate({
        {
          line = 1,
          original = "really",
          fix = "delete",
          replacement = "",
          category = "clarity",
          message = "Redundant.",
        },
      }, { "It is really redundant." }, 0)

      assert.same({
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 12 },
          original = "really",
          fix = "delete",
          message = "Redundant.",
        },
      }, suggestions)
    end)

    it("gives repeated fragments successive occurrences", function()
      local anchor = require("grammar_vim.anchor")

      local suggestions = anchor.locate({
        {
          line = 1,
          original = "teh",
          fix = "replace",
          replacement = "the",
          category = "correctness",
          message = "Typo.",
        },
        {
          line = 1,
          original = "teh",
          fix = "replace",
          replacement = "the",
          category = "correctness",
          message = "Typo.",
        },
      }, { "teh cat and teh dog" }, 0)

      assert.same(
        {
          { start_row = 0, start_col = 0, end_row = 0, end_col = 3 },
          { start_row = 0, start_col = 12, end_row = 0, end_col = 15 },
        },
        vim.tbl_map(function(suggestion)
          return suggestion.range
        end, suggestions)
      )
    end)

    it("drops fragments that are missing or on a line that was not sent", function()
      local anchor = require("grammar_vim.anchor")

      local suggestions = anchor.locate({
        {
          line = 1,
          original = "dog",
          fix = "replace",
          replacement = "cat",
          category = "correctness",
          message = "Missing.",
        },
        {
          line = 3,
          original = "cat",
          fix = "replace",
          replacement = "dog",
          category = "correctness",
          message = "Out of range.",
        },
        {
          line = 1,
          original = "teh",
          fix = "replace",
          replacement = "the",
          category = "correctness",
          message = "Typo.",
        },
        {
          line = 1,
          original = "teh",
          fix = "replace",
          replacement = "the",
          category = "correctness",
          message = "Typo.",
        },
      }, { "teh cat" }, 0)

      assert.same(
        { "1" },
        vim.tbl_map(function(suggestion)
          return suggestion.id
        end, suggestions)
      )
    end)

    it("offsets rows by the first checked row and counts bytes", function()
      local anchor = require("grammar_vim.anchor")

      local suggestions = anchor.locate({
        {
          line = 1,
          original = "naïf",
          fix = "replace",
          replacement = "naive",
          category = "false_friend",
          message = "French.",
        },
      }, { "Café naïf" }, 10)

      assert.same({ start_row = 10, start_col = 6, end_row = 10, end_col = 11 }, suggestions[1].range)
    end)
  end)
end)
