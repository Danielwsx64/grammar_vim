describe("grammar_vim.findings", function()
  describe("from_payload()", function()
    it("keeps valid items and trims the message", function()
      local findings = require("grammar_vim.findings")

      local result = {
        findings.from_payload({
          suggestions = {
            {
              line = 1,
              original = "has",
              fix = "replace",
              replacement = "have",
              category = "correctness",
              message = " Verb agreement. ",
            },
            {
              line = 2,
              original = "very big",
              fix = "none",
              replacement = "",
              category = "engagement",
              message = "Vague.",
            },
          },
        }),
      }

      assert.same({
        {
          {
            line = 1,
            original = "has",
            fix = "replace",
            replacement = "have",
            category = "correctness",
            message = "Verb agreement.",
          },
          {
            line = 2,
            original = "very big",
            fix = "none",
            replacement = "",
            category = "engagement",
            message = "Vague.",
          },
        },
      }, result)
    end)

    it("drops each kind of invalid item", function()
      local findings = require("grammar_vim.findings")
      local valid = {
        line = 1,
        original = "has",
        fix = "replace",
        replacement = "have",
        category = "correctness",
        message = "Agreement.",
      }

      local result = {
        findings.from_payload({
          suggestions = {
            valid,
            "not a table",
            vim.tbl_extend("force", valid, { line = 0 }),
            vim.tbl_extend("force", valid, { line = 1.5 }),
            vim.tbl_extend("force", valid, { line = "1" }),
            vim.tbl_extend("force", valid, { original = "" }),
            vim.tbl_extend("force", valid, { original = "two\nlines" }),
            vim.tbl_extend("force", valid, { replacement = 3 }),
            vim.tbl_extend("force", valid, { replacement = "a\nb" }),
            vim.tbl_extend("force", valid, { category = "spelling" }),
            vim.tbl_extend("force", valid, { message = " " }),
            vim.tbl_extend("force", valid, { fix = "rewrite" }),
            vim.tbl_extend("force", valid, { replacement = "" }),
            vim.tbl_extend("force", valid, { replacement = "has" }),
            { line = 1, original = "has", replacement = "have", category = "correctness", message = "Agreement." },
            { line = 1, original = "has", fix = "replace", replacement = "have", category = "correctness" },
          },
        }),
      }

      assert.same({ { valid } }, result)
    end)

    it("keeps deletions and advice, blanking their replacement", function()
      local findings = require("grammar_vim.findings")

      local result = {
        findings.from_payload({
          suggestions = {
            {
              line = 1,
              original = "really",
              fix = "delete",
              replacement = "really",
              category = "clarity",
              message = "Redundant.",
            },
            {
              line = 2,
              original = "thing",
              fix = "none",
              replacement = "item",
              category = "engagement",
              message = "Vague.",
            },
          },
        }),
      }

      assert.same({
        {
          {
            line = 1,
            original = "really",
            fix = "delete",
            replacement = "",
            category = "clarity",
            message = "Redundant.",
          },
          { line = 2, original = "thing", fix = "none", replacement = "", category = "engagement", message = "Vague." },
        },
      }, result)
    end)

    it("keeps an empty list as clean text", function()
      local findings = require("grammar_vim.findings")

      assert.same({ {} }, { findings.from_payload({ suggestions = {} }) })
    end)

    it("reports a payload without a suggestion list", function()
      local findings = require("grammar_vim.findings")
      local missing = { nil, "reply did not contain the suggestion list" }

      assert.same({ missing, missing, missing }, {
        { findings.from_payload(nil) },
        { findings.from_payload({}) },
        { findings.from_payload({ suggestions = { line = 1 } }) },
      })
    end)
  end)

  describe("in_categories()", function()
    it("keeps only findings in the given categories", function()
      local findings = require("grammar_vim.findings")
      local typo = {
        line = 1,
        original = "teh",
        fix = "replace",
        replacement = "the",
        category = "correctness",
        message = "Typo.",
      }
      local vague =
        { line = 2, original = "thing", fix = "none", replacement = "", category = "engagement", message = "Vague." }
      local wordy = {
        line = 3,
        original = "in order to",
        fix = "replace",
        replacement = "to",
        category = "clarity",
        message = "Wordy.",
      }

      assert.same({ typo, wordy }, findings.in_categories({ typo, vague, wordy }, { "clarity", "correctness" }))
    end)

    it("keeps an empty list empty", function()
      local findings = require("grammar_vim.findings")

      assert.same({}, findings.in_categories({}, { "correctness" }))
    end)
  end)
end)
