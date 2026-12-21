describe("grammar_vim.providers.anthropic", function()
  describe("build_request()", function()
    it("forces the suggestion tool with the shared schema", function()
      local anthropic = require("grammar_vim.providers.anthropic")

      local request = anthropic.build_request(
        { system = "Be helpful.", user = "1| I has a cat.", schema = { title = "schema fixture" } },
        {
          adapter = "anthropic",
          model = "claude-test",
          base_url = "https://api.anthropic.com/",
          api_key_env = "ANTHROPIC_API_KEY",
        },
        "sk-test"
      )

      assert.same({
        url = "https://api.anthropic.com/v1/messages",
        headers = {
          ["anthropic-version"] = "2023-06-01",
          ["content-type"] = "application/json",
          ["x-api-key"] = "sk-test",
        },
        body = {
          model = "claude-test",
          max_tokens = 8192,
          system = "Be helpful.",
          messages = { { role = "user", content = "1| I has a cat." } },
          tools = {
            {
              name = "report_suggestions",
              description = "Report every suggestion found in the text.",
              input_schema = { title = "schema fixture" },
            },
          },
          tool_choice = { type = "tool", name = "report_suggestions" },
        },
      }, vim.tbl_extend("force", request, { body = vim.json.decode(request.body) }))
    end)

    it("sends the temperature only when configured", function()
      local anthropic = require("grammar_vim.providers.anthropic")
      local provider_config = { adapter = "anthropic", model = "m", base_url = "https://api.anthropic.com" }

      local default_request = anthropic.build_request({ system = "s", user = "u", schema = {} }, provider_config, "k")
      local tuned_request = anthropic.build_request(
        { system = "s", user = "u", schema = {} },
        vim.tbl_extend("force", provider_config, { temperature = 0.2 }),
        "k"
      )

      assert.same({ nil, 0.2 }, {
        vim.json.decode(default_request.body).temperature,
        vim.json.decode(tuned_request.body).temperature,
      })
    end)

    it("sends the configured api_version", function()
      local anthropic = require("grammar_vim.providers.anthropic")

      local request = anthropic.build_request(
        { system = "s", user = "u" },
        { adapter = "anthropic", model = "m", base_url = "https://proxy.example.com", api_version = "2024-01-01" },
        "sk-test"
      )

      assert.same(
        { "https://proxy.example.com/v1/messages", "2024-01-01" },
        { request.url, request.headers["anthropic-version"] }
      )
    end)
  end)

  describe("parse_response()", function()
    it("reads the findings from the tool input", function()
      local anthropic = require("grammar_vim.providers.anthropic")
      local body = vim.json.encode({
        id = "msg_1",
        type = "message",
        stop_reason = "tool_use",
        content = {
          { type = "text", text = "Here you go." },
          {
            type = "tool_use",
            id = "toolu_1",
            name = "report_suggestions",
            input = {
              suggestions = {
                {
                  line = 1,
                  original = "has",
                  fix = "replace",
                  replacement = "have",
                  category = "correctness",
                  message = "Agreement.",
                },
                {
                  line = 1,
                  original = "has",
                  fix = "replace",
                  replacement = "have",
                  category = "spelling",
                  message = "Dropped.",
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
      }, { anthropic.parse_response(200, body) })
    end)

    it("reports a reply that is not JSON", function()
      local anthropic = require("grammar_vim.providers.anthropic")

      assert.same({ nil, "reply was not valid JSON" }, { anthropic.parse_response(200, "<html>secret</html>") })
    end)

    it("reports a reply without the tool block", function()
      local anthropic = require("grammar_vim.providers.anthropic")
      local body = vim.json.encode({ stop_reason = "end_turn", content = { { type = "text", text = "No." } } })

      assert.same({ nil, "reply did not contain the suggestion list" }, { anthropic.parse_response(200, body) })
    end)

    it("reports a reply that was cut off", function()
      local anthropic = require("grammar_vim.providers.anthropic")
      local body = vim.json.encode({ stop_reason = "max_tokens", content = {} })

      assert.same({ nil, "reply was cut off before it was complete" }, { anthropic.parse_response(200, body) })
    end)
  end)
end)
