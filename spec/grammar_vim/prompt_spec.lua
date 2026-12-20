describe("grammar_vim.prompt", function()
  describe("build()", function()
    it("numbers the lines and carries the language and style", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({
        lines = { "I has a cat.", "", "It are nice." },
        language = "en-GB",
        style_instruction = "Formal letters to a bank.",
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

    it("describes every category in the instructions", function()
      local prompt = require("grammar_vim.prompt")

      local built = prompt.build({ lines = { "text" }, language = "en-US", style_instruction = "Plain." })

      assert.same({ true, true, true, true, true }, {
        built.system:find("- correctness:", 1, true) ~= nil,
        built.system:find("- clarity:", 1, true) ~= nil,
        built.system:find("- engagement:", 1, true) ~= nil,
        built.system:find("- delivery:", 1, true) ~= nil,
        built.system:find("- false_friend:", 1, true) ~= nil,
      })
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
                replacement = { type = "string" },
                category = {
                  type = "string",
                  enum = { "correctness", "clarity", "engagement", "delivery", "false_friend" },
                },
                message = { type = "string" },
              },
              required = { "line", "original", "replacement", "category", "message" },
              additionalProperties = false,
            },
          },
        },
        required = { "suggestions" },
        additionalProperties = false,
      }, prompt.response_schema())
    end)
  end)
end)
