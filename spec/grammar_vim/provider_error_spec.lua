describe("grammar_vim.provider_error", function()
  after_each(function()
    vim.env.GRAMMAR_VIM_TEST_KEY = nil
  end)

  describe("describe()", function()
    it("gives one actionable message per error kind without the key", function()
      vim.env.GRAMMAR_VIM_TEST_KEY = "sk-very-secret"
      local provider_error = require("grammar_vim.provider_error")
      local context = {
        name = "anthropic",
        provider = {
          adapter = "anthropic",
          model = "claude-test",
          base_url = "https://api.anthropic.com",
          api_key_env = "GRAMMAR_VIM_TEST_KEY",
        },
        timeout = 30000,
      }

      local messages = vim.tbl_map(function(err)
        return provider_error.describe(context, err)
      end, {
        { kind = "auth", status = 401 },
        { kind = "rate_limited", status = 429 },
        { kind = "network" },
        { kind = "bad_request", status = 404 },
        { kind = "unavailable", status = 529 },
        { kind = "bad_response", status = 302 },
        { kind = "bad_response" },
        { kind = "timeout" },
        { kind = "cancelled" },
      })

      assert.same({
        "anthropic rejected the API key (HTTP 401); check environment variable GRAMMAR_VIM_TEST_KEY",
        "anthropic is rate limiting requests; wait a moment and try again",
        "could not reach anthropic at https://api.anthropic.com; check the connection and base_url",
        "anthropic rejected the request (HTTP 404); check model claude-test and base_url",
        "anthropic is unavailable (HTTP 529); try again later",
        "anthropic sent an unexpected reply (HTTP 302)",
        "anthropic sent an unexpected reply",
        "anthropic did not answer within 30000 ms; try again or raise timeout",
        "the check was cancelled",
      }, messages)
    end)

    it("names the key command when it is the source", function()
      local provider_error = require("grammar_vim.provider_error")

      local message = provider_error.describe({
        name = "work",
        provider = {
          adapter = "anthropic",
          model = "m",
          base_url = "https://api.anthropic.com",
          api_key_cmd = { "pass", "show", "secret/path" },
        },
        timeout = 1000,
      }, { kind = "auth", status = 403 })

      assert.are.equal("work rejected the API key (HTTP 403); check api_key_cmd (pass)", message)
    end)

    it("suggests starting ollama when it cannot be reached", function()
      local provider_error = require("grammar_vim.provider_error")

      local message = provider_error.describe({
        name = "ollama",
        provider = { adapter = "ollama", model = "llama", base_url = "http://localhost:11434" },
        timeout = 1000,
      }, { kind = "network" })

      assert.are.equal("could not reach ollama at http://localhost:11434; is ollama serve running?", message)
    end)
  end)
end)
