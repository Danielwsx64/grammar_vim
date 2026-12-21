describe("grammar_vim.providers.openai", function()
  describe("build_request()", function()
    it("asks for strict JSON matching the shared schema", function()
      local openai = require("grammar_vim.providers.openai")

      local request = openai.build_request(
        { system = "Be helpful.", user = "1| I has a cat.", schema = { title = "schema fixture" } },
        {
          adapter = "openai",
          model = "gpt-test",
          base_url = "https://api.openai.com/v1/",
          api_key_env = "OPENAI_API_KEY",
        },
        "sk-test"
      )

      assert.same({
        url = "https://api.openai.com/v1/chat/completions",
        headers = { ["content-type"] = "application/json", authorization = "Bearer sk-test" },
        body = {
          model = "gpt-test",
          messages = {
            { role = "system", content = "Be helpful." },
            { role = "user", content = "1| I has a cat." },
          },
          response_format = {
            type = "json_schema",
            json_schema = { name = "suggestions", strict = true, schema = { title = "schema fixture" } },
          },
        },
      }, vim.tbl_extend("force", request, { body = vim.json.decode(request.body) }))
    end)

    it("sends the temperature only when configured", function()
      local openai = require("grammar_vim.providers.openai")
      local provider_config = { adapter = "openai", model = "m", base_url = "https://api.openai.com/v1" }

      local default_request = openai.build_request({ system = "s", user = "u", schema = {} }, provider_config, "k")
      local tuned_request = openai.build_request(
        { system = "s", user = "u", schema = {} },
        vim.tbl_extend("force", provider_config, { temperature = 0.2 }),
        "k"
      )

      assert.same({ nil, 0.2 }, {
        vim.json.decode(default_request.body).temperature,
        vim.json.decode(tuned_request.body).temperature,
      })
    end)

    it("sends no authorization header without a key", function()
      local openai = require("grammar_vim.providers.openai")

      local request = openai.build_request(
        { system = "s", user = "u" },
        { adapter = "openai", model = "m", base_url = "http://localhost:8080/v1", api_key_env = false },
        nil
      )

      assert.same({ ["content-type"] = "application/json" }, request.headers)
    end)
  end)

  describe("parse_response()", function()
    it("reads the findings from the message content", function()
      local openai = require("grammar_vim.providers.openai")
      local body = vim.json.encode({
        choices = {
          {
            finish_reason = "stop",
            message = {
              role = "assistant",
              content = vim.json.encode({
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
      }, { openai.parse_response(200, body) })
    end)

    it("reports replies it cannot use", function()
      local openai = require("grammar_vim.providers.openai")

      local results = vim.tbl_map(function(reply)
        return { openai.parse_response(200, reply) }
      end, {
        "<html>secret</html>",
        "42",
        vim.json.encode({ choices = {} }),
        vim.json.encode({ choices = { { finish_reason = "length", message = { content = "{" } } } }),
        vim.json.encode({ choices = { { finish_reason = "stop", message = { refusal = "No." } } } }),
        vim.json.encode({ choices = { { finish_reason = "stop", message = { content = "not json" } } } }),
        vim.json.encode({ choices = { { finish_reason = "stop", message = { content = "null" } } } }),
        vim.json.encode({ choices = { { finish_reason = "stop", message = { role = "assistant" } } } }),
        vim.json.encode({ choices = { { finish_reason = "content_filter", message = { role = "assistant" } } } }),
      })

      assert.same({
        { nil, "reply was not valid JSON" },
        { nil, "reply was not valid JSON" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "reply was cut off before it was complete" },
        { nil, "refused to review the text" },
        { nil, "reply was not valid JSON" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "blocked the reply (content_filter)" },
      }, results)
    end)
  end)
end)
