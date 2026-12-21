describe("grammar_vim.providers.gemini", function()
  describe("build_request()", function()
    it("asks for JSON matching the shared schema with the key in a header", function()
      local gemini = require("grammar_vim.providers.gemini")

      local request = gemini.build_request(
        { system = "Be helpful.", user = "1| I has a cat.", schema = { title = "schema fixture" } },
        {
          adapter = "gemini",
          model = "gemini-test",
          base_url = "https://generativelanguage.googleapis.com/",
          api_key_env = "GEMINI_API_KEY",
        },
        "gm-test"
      )

      assert.same({
        url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-test:generateContent",
        headers = { ["content-type"] = "application/json", ["x-goog-api-key"] = "gm-test" },
        body = {
          systemInstruction = { parts = { { text = "Be helpful." } } },
          contents = { { role = "user", parts = { { text = "1| I has a cat." } } } },
          generationConfig = {
            responseMimeType = "application/json",
            responseJsonSchema = { title = "schema fixture" },
          },
        },
      }, vim.tbl_extend("force", request, { body = vim.json.decode(request.body) }))
    end)

    it("sends the temperature only when configured", function()
      local gemini = require("grammar_vim.providers.gemini")
      local provider_config =
        { adapter = "gemini", model = "m", base_url = "https://generativelanguage.googleapis.com" }

      local default_request = gemini.build_request({ system = "s", user = "u", schema = {} }, provider_config, "k")
      local tuned_request = gemini.build_request(
        { system = "s", user = "u", schema = {} },
        vim.tbl_extend("force", provider_config, { temperature = 0.2 }),
        "k"
      )

      assert.same({ nil, 0.2 }, {
        vim.json.decode(default_request.body).generationConfig.temperature,
        vim.json.decode(tuned_request.body).generationConfig.temperature,
      })
    end)

    it("puts the configured api_version in the path", function()
      local gemini = require("grammar_vim.providers.gemini")

      local request = gemini.build_request(
        { system = "s", user = "u" },
        { adapter = "gemini", model = "m", base_url = "https://example.com", api_version = "v1" },
        "gm-test"
      )

      assert.are.equal("https://example.com/v1/models/m:generateContent", request.url)
    end)
  end)

  describe("parse_response()", function()
    it("reads the findings from the JSON text part", function()
      local gemini = require("grammar_vim.providers.gemini")
      local body = vim.json.encode({
        candidates = {
          {
            finishReason = "STOP",
            content = {
              role = "model",
              parts = {
                {
                  text = vim.json.encode({
                    suggestions = {
                      {
                        line = 1,
                        original = "has",
                        fix = "replace",
                        replacement = "have",
                        category = "correctness",
                        message = "Agreement.",
                      },
                    },
                  }),
                },
              },
            },
          },
        },
      })

      assert.same({
        {
          {
            line = 1,
            original = "has",
            fix = "replace",
            replacement = "have",
            category = "correctness",
            message = "Agreement.",
          },
        },
      }, { gemini.parse_response(200, body) })
    end)

    it("reports replies it cannot use", function()
      local gemini = require("grammar_vim.providers.gemini")

      local results = vim.tbl_map(function(reply)
        return { gemini.parse_response(200, reply) }
      end, {
        "<html>secret</html>",
        vim.json.encode({ promptFeedback = { blockReason = "SAFETY" } }),
        vim.json.encode({ candidates = { { finishReason = "MAX_TOKENS", content = { parts = { { text = "{" } } } } } }),
        vim.json.encode({ candidates = { { finishReason = "SAFETY" } } }),
        vim.json.encode({ candidates = {} }),
        vim.json.encode({ candidates = { { finishReason = "STOP", content = { parts = {} } } } }),
        vim.json.encode({ candidates = { { finishReason = "STOP", content = { parts = { { text = "not json" } } } } } }),
        vim.json.encode({ candidates = { { finishReason = "STOP", content = { parts = { { text = "null" } } } } } }),
      })

      assert.same({
        { nil, "reply was not valid JSON" },
        { nil, "blocked the text (SAFETY)" },
        { nil, "reply was cut off before it was complete" },
        { nil, "blocked the reply (SAFETY)" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "reply was not valid JSON" },
        { nil, "reply did not contain the suggestion list" },
      }, results)
    end)
  end)
end)
