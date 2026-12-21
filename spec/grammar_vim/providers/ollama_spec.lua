describe("grammar_vim.providers.ollama", function()
  describe("build_request()", function()
    it("asks for a single reply shaped by the shared schema", function()
      local ollama = require("grammar_vim.providers.ollama")

      local request = ollama.build_request(
        { system = "Be helpful.", user = "1| I has a cat.", schema = { title = "schema fixture" } },
        { adapter = "ollama", model = "llama-test", base_url = "http://localhost:11434/" },
        nil
      )

      assert.same({
        url = "http://localhost:11434/api/chat",
        headers = { ["content-type"] = "application/json" },
        body = {
          model = "llama-test",
          stream = false,
          format = { title = "schema fixture" },
          messages = {
            { role = "system", content = "Be helpful." },
            { role = "user", content = "1| I has a cat." },
          },
        },
      }, vim.tbl_extend("force", request, { body = vim.json.decode(request.body) }))
    end)

    it("sends num_ctx when configured", function()
      local ollama = require("grammar_vim.providers.ollama")

      local request = ollama.build_request(
        { system = "s", user = "u" },
        { adapter = "ollama", model = "m", base_url = "http://localhost:11434", num_ctx = 16384 },
        nil
      )

      assert.same({ num_ctx = 16384 }, vim.json.decode(request.body).options)
    end)

    it("sends the temperature as an option", function()
      local ollama = require("grammar_vim.providers.ollama")

      local request = ollama.build_request(
        { system = "s", user = "u" },
        { adapter = "ollama", model = "m", base_url = "http://localhost:11434", num_ctx = 8192, temperature = 0 },
        nil
      )

      assert.same({ num_ctx = 8192, temperature = 0 }, vim.json.decode(request.body).options)
    end)

    it("sends a key only when one is configured", function()
      local ollama = require("grammar_vim.providers.ollama")

      local request = ollama.build_request(
        { system = "s", user = "u" },
        { adapter = "ollama", model = "m", base_url = "https://ollama.example.com", api_key_env = "OLLAMA_KEY" },
        "ol-test"
      )

      assert.same({ ["content-type"] = "application/json", authorization = "Bearer ol-test" }, request.headers)
    end)
  end)

  describe("parse_response()", function()
    it("reads the findings from the message content", function()
      local ollama = require("grammar_vim.providers.ollama")
      local body = vim.json.encode({
        done = true,
        done_reason = "stop",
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
      }, { ollama.parse_response(200, body) })
    end)

    it("reports replies it cannot use", function()
      local ollama = require("grammar_vim.providers.ollama")

      local results = vim.tbl_map(function(reply)
        return { ollama.parse_response(200, reply) }
      end, {
        "<html>secret</html>",
        vim.json.encode({ done = true, done_reason = "length", message = { content = "{" } }),
        vim.json.encode({ done = true }),
        vim.json.encode({ done = true, message = { content = "not json" } }),
        vim.json.encode({ done = true, message = { content = "{}" } }),
      })

      assert.same({
        { nil, "reply was not valid JSON" },
        { nil, "reply was cut off before it was complete" },
        { nil, "reply did not contain the suggestion list" },
        { nil, "reply was not valid JSON" },
        { nil, "reply did not contain the suggestion list" },
      }, results)
    end)
  end)
end)
