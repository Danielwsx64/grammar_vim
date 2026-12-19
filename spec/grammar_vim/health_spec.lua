describe("grammar_vim.health", function()
  local original_health = {
    start = vim.health.start,
    ok = vim.health.ok,
    warn = vim.health.warn,
    error = vim.health.error,
  }

  before_each(function()
    package.loaded["grammar_vim.config"] = nil
    package.loaded["grammar_vim.health"] = nil
    vim.g.grammar_vim = nil
    vim.env.ANTHROPIC_API_KEY = nil
  end)

  after_each(function()
    for level, original in pairs(original_health) do
      vim.health[level] = original
    end
    vim.g.grammar_vim = nil
    vim.env.ANTHROPIC_API_KEY = nil
    package.loaded.telescope = nil
    package.preload.telescope = nil
  end)

  describe("check()", function()
    it("reports everything green with only the environment variable set", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.env.ANTHROPIC_API_KEY = "sk-ant-secret"
      package.loaded.telescope = {}

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        { "ok", "configuration is valid" },
        { "ok", "provider anthropic (adapter anthropic, model claude-sonnet-5-5, base_url https://api.anthropic.com)" },
        { "ok", "API key for anthropic resolved from environment variable ANTHROPIC_API_KEY" },
        { "ok", "telescope.nvim found" },
      }, reported)
    end)

    it("never reports the key", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.g.grammar_vim = { providers = { anthropic = { api_key_cmd = { "printf", "sk-cmd-secret" } } } }

      require("grammar_vim.health").check()

      assert.is_nil(vim.inspect(reported):find("sk-cmd-secret", 1, true))
    end)

    it("warns with advice when the environment variable is missing", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      package.loaded.telescope = {}

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        { "ok", "configuration is valid" },
        { "ok", "provider anthropic (adapter anthropic, model claude-sonnet-5-5, base_url https://api.anthropic.com)" },
        {
          "warn",
          "API key for anthropic could not be resolved: ANTHROPIC_API_KEY is not set; export it or set api_key_cmd",
          {
            "Export the environment variable named by api_key_env, or set api_key_cmd to a command that prints the key",
          },
        },
        { "ok", "telescope.nvim found" },
      }, reported)
    end)

    it("warns when the key command fails", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.g.grammar_vim = { providers = { anthropic = { api_key_cmd = { "false" } } } }
      package.loaded.telescope = {}

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        { "ok", "configuration is valid" },
        { "ok", "provider anthropic (adapter anthropic, model claude-sonnet-5-5, base_url https://api.anthropic.com)" },
        {
          "warn",
          "API key for anthropic could not be resolved: api_key_cmd failed with exit code 1",
          {
            "Export the environment variable named by api_key_env, or set api_key_cmd to a command that prints the key",
          },
        },
        { "ok", "telescope.nvim found" },
      }, reported)
    end)

    it("reports that ollama needs no key", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.g.grammar_vim = { provider = "ollama" }
      package.loaded.telescope = {}

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        { "ok", "configuration is valid" },
        { "ok", "provider ollama (adapter ollama, model llama3.1, base_url http://localhost:11434)" },
        { "ok", "ollama needs no API key" },
        { "ok", "telescope.nvim found" },
      }, reported)
    end)

    it("reports an invalid configuration", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.g.grammar_vim = { colour = "red" }
      vim.env.ANTHROPIC_API_KEY = "sk-ant-secret"
      package.loaded.telescope = {}

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        {
          "error",
          "invalid configuration: unknown option: colour",
          {
            "Fix the option in setup() or vim.g.grammar_vim; the defaults or the last valid configuration stay in use",
          },
        },
        { "ok", "provider anthropic (adapter anthropic, model claude-sonnet-5-5, base_url https://api.anthropic.com)" },
        { "ok", "API key for anthropic resolved from environment variable ANTHROPIC_API_KEY" },
        { "ok", "telescope.nvim found" },
      }, reported)
    end)

    it("warns when telescope is missing", function()
      local reported = {}
      for level in pairs(original_health) do
        vim.health[level] = function(message, advice)
          table.insert(reported, { level, message, advice })
        end
      end
      vim.env.ANTHROPIC_API_KEY = "sk-ant-secret"
      package.preload.telescope = function()
        error("module 'telescope' not found")
      end

      require("grammar_vim.health").check()

      assert.same({
        { "start", "grammar_vim" },
        { "ok", "Neovim >= 0.11" },
        { "ok", "curl found" },
        { "ok", "configuration is valid" },
        { "ok", "provider anthropic (adapter anthropic, model claude-sonnet-5-5, base_url https://api.anthropic.com)" },
        { "ok", "API key for anthropic resolved from environment variable ANTHROPIC_API_KEY" },
        { "warn", "telescope.nvim not installed; the suggestion list falls back to vim.ui.select" },
      }, reported)
    end)
  end)
end)
