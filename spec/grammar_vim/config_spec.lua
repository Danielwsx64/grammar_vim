local CATEGORIES = { "correctness", "clarity", "engagement", "delivery", "false_friend", "fluency" }

local function expected_defaults()
  return {
    provider = "anthropic",
    providers = {
      anthropic = {
        adapter = "anthropic",
        model = "claude-sonnet-5-5",
        base_url = "https://api.anthropic.com",
        api_key_env = "ANTHROPIC_API_KEY",
      },
      gemini = {
        adapter = "gemini",
        model = "gemini-3.5-flash-lite",
        base_url = "https://generativelanguage.googleapis.com",
        api_key_env = "GEMINI_API_KEY",
      },
      openai = {
        adapter = "openai",
        model = "gpt-5-mini",
        base_url = "https://api.openai.com/v1",
        api_key_env = "OPENAI_API_KEY",
      },
      ollama = {
        adapter = "ollama",
        model = "llama3.1",
        base_url = "http://localhost:11434",
        temperature = 0,
      },
    },
    styles = {
      professional = "Professional writing for colleagues and clients: polite, precise and formal, without slang.",
      natural = "Natural everyday writing: friendly and clear, as a fluent native speaker would write it.",
      technical = "Technical writing for engineers: precise, concise and unambiguous, keeping domain terms intact.",
    },
    style = "natural",
    language = "en-US",
    categories = vim.deepcopy(CATEGORIES),
    filetypes = {},
    virtual_text = "cursor",
    preview = false,
    wrap = true,
    timeout = 30000,
    chunk_size = 6000,
  }
end

describe("grammar_vim.config", function()
  before_each(function()
    package.loaded["grammar_vim.config"] = nil
    vim.g.grammar_vim = nil
  end)

  after_each(function()
    vim.g.grammar_vim = nil
  end)

  describe("resolve()", function()
    it("returns the defaults without options", function()
      local config = require("grammar_vim.config")

      assert.same({ expected_defaults(), nil }, { config.resolve(nil, nil) })
    end)

    it("applies setup options over global options over defaults", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.language = "en-GB"
      expected.wrap = false
      expected.provider = "gemini"

      local resolved = config.resolve(
        { language = "en-GB", provider = "openai" },
        { provider = "gemini", wrap = false }
      )

      assert.same(expected, resolved)
    end)

    it("keeps built-in provider fields when only the model is overridden", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.providers.anthropic.model = "claude-haiku-5-5"

      local resolved = config.resolve(nil, { providers = { anthropic = { model = "claude-haiku-5-5" } } })

      assert.same(expected, resolved)
    end)

    it("replaces list options instead of merging them by index", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.categories = { "clarity" }
      expected.filetypes = { "markdown" }
      expected.providers.anthropic.api_key_cmd = { "pass", "show", "anthropic" }

      local resolved = config.resolve({
        filetypes = { "text", "gitcommit" },
        providers = { anthropic = { api_key_cmd = { "pass", "show", "work", "anthropic" } } },
      }, {
        categories = { "clarity" },
        filetypes = { "markdown" },
        providers = { anthropic = { api_key_cmd = { "pass", "show", "anthropic" } } },
      })

      assert.same(expected, resolved)
    end)

    it("accepts a user-defined provider and style", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.provider = "groq"
      expected.style = "academic"
      expected.styles.academic = "Academic papers"
      expected.providers.groq = {
        adapter = "openai",
        model = "llama-3.3-70b",
        base_url = "https://api.groq.com/openai/v1",
        api_key_env = "GROQ_API_KEY",
      }

      local resolved = config.resolve(nil, {
        provider = "groq",
        style = "academic",
        styles = { academic = "Academic papers" },
        providers = {
          groq = {
            adapter = "openai",
            model = "llama-3.3-70b",
            base_url = "https://api.groq.com/openai/v1",
            api_key_env = "GROQ_API_KEY",
          },
        },
      })

      assert.same(expected, resolved)
    end)

    it("accepts api_key_env = false and local http endpoints", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.providers.openai.api_key_env = false
      expected.providers.openai.base_url = "http://127.0.0.1:8080/v1"
      expected.providers.ollama.base_url = "http://[::1]:11434"

      local resolved = config.resolve(nil, {
        providers = {
          openai = { api_key_env = false, base_url = "http://127.0.0.1:8080/v1" },
          ollama = { base_url = "http://[::1]:11434" },
        },
      })

      assert.same(expected, resolved)
    end)

    it("accepts an api_version override", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.providers.anthropic.api_version = "2023-06-01"

      local resolved = config.resolve(nil, { providers = { anthropic = { api_version = "2023-06-01" } } })

      assert.same(expected, resolved)
    end)

    local failures = {
      {
        label = "rejects an unknown option",
        setup_opts = { colour = "red" },
        message = "unknown option: colour",
      },
      {
        label = "rejects an unknown provider field",
        setup_opts = { providers = { anthropic = { endpoint = "https://example.com" } } },
        message = "unknown option: providers.anthropic.endpoint",
      },
      {
        label = "rejects a wrong option type",
        setup_opts = { timeout = "fast" },
        message = "timeout: expected number, got string",
      },
      {
        label = "rejects virtual_text = true",
        setup_opts = { virtual_text = true },
        message = 'virtual_text must be "cursor", "always" or false',
      },
      {
        label = "rejects an unknown virtual_text mode",
        setup_opts = { virtual_text = "yes" },
        message = 'virtual_text must be "cursor", "always" or false',
      },
      {
        label = "rejects preview = true",
        setup_opts = { preview = true },
        message = 'preview must be "cursor" or false',
      },
      {
        label = "rejects preview = always",
        setup_opts = { preview = "always" },
        message = 'preview must be "cursor" or false',
      },
      {
        label = "rejects an unknown preview mode",
        setup_opts = { preview = "yes" },
        message = 'preview must be "cursor" or false',
      },
      {
        label = "rejects a non-positive timeout",
        setup_opts = { timeout = 0 },
        message = "timeout: expected a positive integer of milliseconds",
      },
      {
        label = "rejects a provider missing from providers",
        setup_opts = { provider = "mistral" },
        message = "provider mistral is not defined in providers",
      },
      {
        label = "rejects a style missing from styles",
        setup_opts = { style = "poetic" },
        message = "style poetic is not defined in styles",
      },
      {
        label = "rejects an unknown category",
        setup_opts = { categories = { "clarity", "spelling" } },
        message = "categories: unknown category spelling (valid: correctness, clarity, engagement, delivery, false_friend, fluency)",
      },
      {
        label = "rejects an empty categories list",
        setup_opts = { categories = {} },
        message = "categories: expected at least one category",
      },
      {
        label = "rejects a remote http endpoint",
        setup_opts = { providers = { openai = { base_url = "http://api.example.com/v1" } } },
        message = "providers.openai.base_url must use https:// (http:// is allowed only for localhost)",
      },
      {
        label = "rejects a localhost lookalike endpoint",
        setup_opts = { providers = { ollama = { base_url = "http://localhost@example.com" } } },
        message = "providers.ollama.base_url must use https:// (http:// is allowed only for localhost)",
      },
      {
        label = "rejects a custom provider without an adapter",
        setup_opts = { providers = { groq = { model = "llama", base_url = "https://api.groq.com" } } },
        message = "providers.groq.adapter is required",
      },
      {
        label = "rejects an unknown adapter",
        setup_opts = { providers = { anthropic = { adapter = "cohere" } } },
        message = "providers.anthropic.adapter must be one of: anthropic, gemini, openai, ollama",
      },
      {
        label = "rejects an empty api_key_cmd",
        setup_opts = { providers = { anthropic = { api_key_cmd = {} } } },
        message = "providers.anthropic.api_key_cmd must be a non-empty list of strings",
      },
      {
        label = "rejects a num_ctx that is not a positive integer",
        setup_opts = { providers = { ollama = { num_ctx = 0 } } },
        message = "providers.ollama.num_ctx must be a positive integer",
      },
      {
        label = "rejects a temperature outside 0 to 2",
        setup_opts = { providers = { anthropic = { temperature = 3 } } },
        message = "providers.anthropic.temperature must be between 0 and 2",
      },
      {
        label = "rejects a temperature that is not a number",
        setup_opts = { providers = { anthropic = { temperature = "low" } } },
        message = "providers.anthropic.temperature: expected number, got string",
      },
      {
        label = "rejects a model that would change the endpoint",
        setup_opts = { providers = { gemini = { model = "../files?x=1" } } },
        message = "providers.gemini.model must contain only letters, digits, dots, dashes, underscores, colons and slashes",
      },
      {
        label = "rejects a model that climbs out of the path",
        setup_opts = { providers = { gemini = { model = "../tunedModels/x" } } },
        message = "providers.gemini.model must contain only letters, digits, dots, dashes, underscores, colons and slashes",
      },
      {
        label = "rejects an api_version that could inject a header",
        setup_opts = { providers = { anthropic = { api_version = "2023\nx-evil: 1" } } },
        message = "providers.anthropic.api_version must contain only letters, digits, dots, dashes and underscores",
      },
      {
        label = "rejects api_key_env = true",
        setup_opts = { providers = { anthropic = { api_key_env = true } } },
        message = "providers.anthropic.api_key_env must be a variable name or false",
      },
      {
        label = "rejects an empty style instruction",
        setup_opts = { styles = { natural = " " } },
        message = "styles.natural: expected a non-empty instruction",
      },
      {
        label = "rejects categories that are not a list",
        setup_opts = { categories = { clarity = true } },
        message = "categories: expected a list of strings",
      },
      {
        label = "rejects filetypes that are not a table",
        setup_opts = { filetypes = "markdown" },
        message = "filetypes: expected table, got string",
      },
      {
        label = "rejects a non-string api_key_cmd item",
        setup_opts = { providers = { anthropic = { api_key_cmd = { "pass", 3 } } } },
        message = "providers.anthropic.api_key_cmd[2]: expected string, got number",
      },
      {
        label = "rejects a fractional timeout",
        setup_opts = { timeout = 1.5 },
        message = "timeout: expected a positive integer of milliseconds",
      },
      {
        label = "rejects a wrong chunk_size type",
        setup_opts = { chunk_size = "large" },
        message = "chunk_size: expected number, got string",
      },
      {
        label = "rejects a zero chunk_size",
        setup_opts = { chunk_size = 0 },
        message = "chunk_size: expected a positive integer of characters",
      },
      {
        label = "rejects a negative chunk_size",
        setup_opts = { chunk_size = -100 },
        message = "chunk_size: expected a positive integer of characters",
      },
      {
        label = "rejects a fractional chunk_size",
        setup_opts = { chunk_size = 2.5 },
        message = "chunk_size: expected a positive integer of characters",
      },
      {
        label = "rejects a provider entry that is not a table",
        setup_opts = { providers = { anthropic = "claude" } },
        message = "providers.anthropic: expected table, got string",
      },
      {
        label = "rejects list entries among options",
        setup_opts = { "anthropic", wrap = false },
        message = "setup(): expected named fields, got a list entry",
      },
      {
        label = "rejects list entries among providers",
        setup_opts = { providers = { anthropic = {}, { model = "m" } } },
        message = "providers: expected named fields, got a list entry",
      },
      {
        label = "rejects list entries in a provider entry",
        setup_opts = { providers = { anthropic = { "pass", model = "m" } } },
        message = "providers.anthropic: expected named fields, got a list entry",
      },
      {
        label = "rejects list entries among styles",
        setup_opts = { styles = { "formal" } },
        message = "styles: expected named fields, got a list entry",
      },
    }

    for _, failure in ipairs(failures) do
      it(failure.label, function()
        local config = require("grammar_vim.config")

        assert.same({ nil, failure.message }, { config.resolve(nil, failure.setup_opts) })
      end)
    end

    it("accepts every virtual_text mode", function()
      local config = require("grammar_vim.config")

      local modes = vim.tbl_map(function(mode)
        return (config.resolve(nil, { virtual_text = mode }) or {}).virtual_text
      end, { "cursor", "always", false })

      assert.same({ "cursor", "always", false }, modes)
    end)

    it("accepts every preview mode", function()
      local config = require("grammar_vim.config")

      local modes = vim.tbl_map(function(mode)
        return (config.resolve(nil, { preview = mode }) or {}).preview
      end, { "cursor", false })

      assert.same({ "cursor", false }, modes)
    end)

    it("rejects a literal api_key without echoing it", function()
      local config = require("grammar_vim.config")

      local resolved, err = config.resolve(nil, { providers = { anthropic = { api_key = "sk-secret-value" } } })

      assert.same(
        { nil, "providers.anthropic.api_key is not supported; use api_key_env or api_key_cmd" },
        { resolved, err }
      )
    end)

    it("rejects a global config that is not a table", function()
      local config = require("grammar_vim.config")

      assert.same({ nil, "vim.g.grammar_vim: expected table, got string" }, { config.resolve("anthropic", nil) })
    end)
  end)

  describe("apply()", function()
    it("stores a valid config", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.wrap = false

      local applied = { config.apply({ wrap = false }) }

      assert.same({ { true }, { expected, nil } }, { applied, { config.get() } })
    end)

    it("keeps the previous config when the new one is invalid", function()
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.wrap = false
      config.apply({ wrap = false })

      local applied = { config.apply({ wrap = "no" }) }

      assert.same({
        { nil, "wrap: expected boolean, got string" },
        { expected, "wrap: expected boolean, got string" },
      }, { applied, { config.get() } })
    end)
  end)

  describe("get()", function()
    it("returns the defaults when setup was never called", function()
      local config = require("grammar_vim.config")

      assert.same({ expected_defaults(), nil }, { config.get() })
    end)

    it("reads vim.g.grammar_vim on first use", function()
      vim.g.grammar_vim = { style = "technical" }
      local config = require("grammar_vim.config")
      local expected = expected_defaults()
      expected.style = "technical"

      assert.same({ expected, nil }, { config.get() })
    end)

    it("returns the defaults and the error when vim.g.grammar_vim is invalid", function()
      vim.g.grammar_vim = { wrap = 1 }
      local config = require("grammar_vim.config")

      assert.same({ expected_defaults(), "wrap: expected boolean, got number" }, { config.get() })
    end)
  end)
end)
