describe("grammar_vim.api_key", function()
  after_each(function()
    vim.env.GRAMMAR_VIM_TEST_KEY = nil
  end)

  describe("is_required()", function()
    it("requires a key for an environment variable or a command only", function()
      local api_key = require("grammar_vim.api_key")
      local base = { adapter = "openai", model = "model", base_url = "https://example.com" }

      assert.same({ true, true, false, false }, {
        api_key.is_required(vim.tbl_extend("force", base, { api_key_env = "GRAMMAR_VIM_TEST_KEY" })),
        api_key.is_required(vim.tbl_extend("force", base, { api_key_cmd = { "pass" } })),
        api_key.is_required(base),
        api_key.is_required(vim.tbl_extend("force", base, { api_key_env = false })),
      })
    end)
  end)

  describe("describe_source()", function()
    it("names the source without the command arguments", function()
      local api_key = require("grammar_vim.api_key")
      local base = { adapter = "openai", model = "model", base_url = "https://example.com" }

      assert.same({ "environment variable GRAMMAR_VIM_TEST_KEY", "api_key_cmd (pass)" }, {
        api_key.describe_source(vim.tbl_extend("force", base, { api_key_env = "GRAMMAR_VIM_TEST_KEY" })),
        api_key.describe_source(
          vim.tbl_extend("force", base, { api_key_env = "X", api_key_cmd = { "pass", "show", "secret/path" } })
        ),
      })
    end)

    it("returns nil without a key source", function()
      local api_key = require("grammar_vim.api_key")

      assert.is_nil(api_key.describe_source({ adapter = "ollama", model = "llama", base_url = "http://localhost" }))
    end)
  end)

  describe("resolve_now()", function()
    it("reads and trims the environment variable", function()
      vim.env.GRAMMAR_VIM_TEST_KEY = " sk-from-env\n"
      local api_key = require("grammar_vim.api_key")

      local resolved = {
        api_key.resolve_now({
          adapter = "openai",
          model = "model",
          base_url = "https://example.com",
          api_key_env = "GRAMMAR_VIM_TEST_KEY",
        }),
      }

      assert.same({ "sk-from-env" }, resolved)
    end)

    it("reports an unset or blank environment variable", function()
      local api_key = require("grammar_vim.api_key")
      local provider =
        { adapter = "openai", model = "model", base_url = "https://example.com", api_key_env = "GRAMMAR_VIM_TEST_KEY" }

      local unset = { api_key.resolve_now(provider) }
      vim.env.GRAMMAR_VIM_TEST_KEY = "  "
      local blank = { api_key.resolve_now(provider) }

      assert.same({
        { nil, "GRAMMAR_VIM_TEST_KEY is not set; export it or set api_key_cmd" },
        { nil, "GRAMMAR_VIM_TEST_KEY is not set; export it or set api_key_cmd" },
      }, { unset, blank })
    end)

    it("reads the key from the command and prefers it over the environment", function()
      vim.env.GRAMMAR_VIM_TEST_KEY = "sk-from-env"
      local api_key = require("grammar_vim.api_key")

      local resolved = {
        api_key.resolve_now({
          adapter = "openai",
          model = "model",
          base_url = "https://example.com",
          api_key_env = "GRAMMAR_VIM_TEST_KEY",
          api_key_cmd = { "printf", "sk-from-cmd\n" },
        }),
      }

      assert.same({ "sk-from-cmd" }, resolved)
    end)

    local command_failures = {
      { label = "reports a failing command", command = { "false" }, message = "api_key_cmd failed with exit code 1" },
      {
        label = "reports a command with no output",
        command = { "printf", "" },
        message = "api_key_cmd printed nothing",
      },
      {
        label = "reports a missing executable",
        command = { "grammar-vim-no-such-binary", "secret/path" },
        message = "api_key_cmd executable not found: grammar-vim-no-such-binary",
      },
      { label = "reports a command that times out", command = { "sleep", "5" }, message = "api_key_cmd timed out" },
      {
        label = "reports a key with inner whitespace",
        command = { "printf", "sk-one sk-two" },
        message = "api_key_cmd printed a key with spaces or control characters",
      },
      {
        label = "hides the arguments of a command written as one string",
        command = { "/usr/bin/grammar-vim-missing --token sk-secret" },
        message = "api_key_cmd executable not found: grammar-vim-missing",
      },
    }

    for _, failure in ipairs(command_failures) do
      it(failure.label, function()
        local api_key = require("grammar_vim.api_key")

        local resolved = {
          api_key.resolve_now(
            { adapter = "openai", model = "model", base_url = "https://example.com", api_key_cmd = failure.command },
            100
          ),
        }

        assert.same({ nil, failure.message }, resolved)
      end)
    end

    it("uses the first line of the command output", function()
      local api_key = require("grammar_vim.api_key")

      local resolved = {
        api_key.resolve_now({
          adapter = "openai",
          model = "model",
          base_url = "https://example.com",
          api_key_cmd = { "printf", "sk-first-line\nlogin: me\n" },
        }),
      }

      assert.same({ "sk-first-line" }, resolved)
    end)

    it("rejects an environment variable with a newline inside", function()
      vim.env.GRAMMAR_VIM_TEST_KEY = "sk-one\nheader = injected"
      local api_key = require("grammar_vim.api_key")

      local resolved = {
        api_key.resolve_now({
          adapter = "openai",
          model = "model",
          base_url = "https://example.com",
          api_key_env = "GRAMMAR_VIM_TEST_KEY",
        }),
      }

      assert.same({ nil, "GRAMMAR_VIM_TEST_KEY contains spaces or control characters" }, resolved)
    end)

    it("reports a provider without a key source", function()
      local api_key = require("grammar_vim.api_key")

      local resolved = { api_key.resolve_now({ adapter = "ollama", model = "llama", base_url = "http://localhost" }) }

      assert.same({ nil, "no API key source configured" }, resolved)
    end)
  end)

  describe("resolve()", function()
    it("delivers the missing source error without starting a job", function()
      local api_key = require("grammar_vim.api_key")
      local outcome

      local job = api_key.resolve(
        { adapter = "ollama", model = "llama", base_url = "http://localhost" },
        function(err, key)
          outcome = { err, key }
        end
      )
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ nil, { "no API key source configured", nil } }, { job, outcome })
    end)

    it("returns the running job so it can be cancelled", function()
      local api_key = require("grammar_vim.api_key")
      local outcome

      local job = api_key.resolve(
        { adapter = "openai", model = "model", base_url = "https://example.com", api_key_cmd = { "sleep", "5" } },
        function(err, key)
          outcome = { err, key }
        end
      )
      job:kill(15)
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ "api_key_cmd was killed by signal 15", nil }, outcome)
    end)

    it("delivers the key from the command on the main loop", function()
      local api_key = require("grammar_vim.api_key")
      local outcome

      api_key.resolve({
        adapter = "openai",
        model = "model",
        base_url = "https://example.com",
        api_key_cmd = { "printf", "sk-async" },
      }, function(err, key)
        outcome = { err, key, vim.in_fast_event() }
      end)
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ nil, "sk-async", false }, outcome)
    end)

    it("delivers the environment variable through the callback", function()
      vim.env.GRAMMAR_VIM_TEST_KEY = "sk-from-env"
      local api_key = require("grammar_vim.api_key")
      local outcome

      api_key.resolve(
        { adapter = "openai", model = "model", base_url = "https://example.com", api_key_env = "GRAMMAR_VIM_TEST_KEY" },
        function(err, key)
          outcome = { err, key }
        end
      )
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ nil, "sk-from-env" }, outcome)
    end)

    it("delivers the error of a failing command", function()
      local api_key = require("grammar_vim.api_key")
      local outcome

      api_key.resolve(
        { adapter = "openai", model = "model", base_url = "https://example.com", api_key_cmd = { "false" } },
        function(err, key)
          outcome = { err, key }
        end
      )
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ "api_key_cmd failed with exit code 1", nil }, outcome)
    end)

    it("delivers the error of a missing executable", function()
      local api_key = require("grammar_vim.api_key")
      local outcome

      api_key.resolve({
        adapter = "openai",
        model = "model",
        base_url = "https://example.com",
        api_key_cmd = { "grammar-vim-no-such-binary" },
      }, function(err, key)
        outcome = { err, key }
      end)
      vim.wait(2000, function()
        return outcome ~= nil
      end)

      assert.same({ "api_key_cmd executable not found: grammar-vim-no-such-binary", nil }, outcome)
    end)
  end)
end)
