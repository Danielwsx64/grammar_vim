describe("grammar_vim.prompt", function()
  describe("build()", function()
    it("numbers the lines and carries the language and style", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({
        lines = { "I has a cat.", "", "It are nice." },
        language = "en-GB",
        style_instruction = "Formal letters to a bank.",
        categories = { "correctness" },
      })

      assert.same({
        user = "Review this text:\n\n1| I has a cat.\n2| \n3| It are nice.",
        language_found = true,
        style_found = true,
      }, {
        user = built.user,
        language_found = built.system:find("Write every suggestion for en-GB.", 1, true) ~= nil,
        style_found = built.system:find("Writing style the author wants: Formal letters to a bank.", 1, true) ~= nil,
      })
    end)

    it("describes only the enabled categories", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({
        lines = { "text" },
        language = "en-US",
        style_instruction = "Plain.",
        categories = { "false_friend", "correctness" },
      })

      assert.same({
        "- correctness: spelling, grammar and punctuation mistakes\n"
          .. "- false_friend: words or expressions that look right but mean something else in English, or that are "
          .. "translated word for word and lose the intended meaning",
        "correctness, false_friend",
      }, {
        built.system:match("Categories:\n(.-)\nReport only problems in these categories%."),
        built.system:match("%- category: one of ([^\n]*)"),
      })
    end)

    it("explains the three fix kinds", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({
        lines = { "text" },
        language = "en-US",
        style_instruction = "Plain.",
        categories = { "correctness" },
      })

      assert.same({ true, true, true }, {
        built.system:find('"replace" when the replacement corrects the fragment', 1, true) ~= nil,
        built.system:find('"delete" when the fragment should be removed entirely', 1, true) ~= nil,
        built.system:find('"none" when there is only advice and no direct fix', 1, true) ~= nil,
      })
    end)

    it("carries the schema for the enabled categories", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({
        lines = { "text" },
        language = "en-US",
        style_instruction = "Plain.",
        categories = { "delivery", "clarity" },
      })

      assert.same(prompt.response_schema({ "clarity", "delivery" }), built.schema)
    end)
  end)

  describe("response_schema()", function()
    it("describes a strict list of suggestions", function()
      local prompt = require("grammar_vim.prompt")

      assert.same({
        type = "object",
        properties = {
          suggestions = {
            type = "array",
            items = {
              type = "object",
              properties = {
                line = { type = "integer" },
                original = { type = "string" },
                fix = { type = "string", enum = { "replace", "delete", "none" } },
                replacement = { type = "string" },
                category = {
                  type = "string",
                  enum = { "correctness", "clarity", "engagement", "delivery", "false_friend" },
                },
                message = { type = "string" },
              },
              required = { "line", "original", "fix", "replacement", "category", "message" },
              additionalProperties = false,
            },
          },
        },
        required = { "suggestions" },
        additionalProperties = false,
      }, prompt.response_schema({ "correctness", "clarity", "engagement", "delivery", "false_friend" }))
    end)

    it("limits the category enum to the given categories, in priority order", function()
      local prompt = require("grammar_vim.prompt")

      local schema = prompt.response_schema({ "false_friend", "clarity", "clarity" })

      assert.same(
        { type = "string", enum = { "clarity", "false_friend" } },
        schema.properties.suggestions.items.properties.category
      )
    end)
  end)
end)
