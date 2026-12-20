describe("grammar_vim", function()
  local original_notify = vim.notify
  local original_system = vim.system

  before_each(function()
    package.loaded["grammar_vim"] = nil
    package.loaded["grammar_vim.config"] = nil
    vim.g.grammar_vim = nil
  end)

  after_each(function()
    vim.notify = original_notify
    vim.system = original_system
    vim.g.grammar_vim = nil
    vim.env.ANTHROPIC_API_KEY = nil
  end)

  describe("setup()", function()
    it("merges options over vim.g.grammar_vim", function()
      vim.g.grammar_vim = { provider = "gemini", language = "en-GB" }
      local grammar_vim = require("grammar_vim")
      local config = require("grammar_vim.config")
      local expected = config.resolve({ language = "en-GB" }, { provider = "openai" })

      grammar_vim.setup({ provider = "openai" })

      assert.same({ expected, nil }, { config.get() })
    end)

    it("reports invalid options once and keeps vim.g.grammar_vim", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      vim.g.grammar_vim = { style = "technical" }
      local grammar_vim = require("grammar_vim")
      local config = require("grammar_vim.config")
      local expected = config.resolve({ style = "technical" }, nil)

      grammar_vim.setup({ colour = "red", wrap = "yes" })

      assert.same({
        { { "[grammar_vim] unknown option: colour", vim.log.levels.ERROR, { title = "grammar_vim" } } },
        { expected, "unknown option: colour" },
      }, { calls, { config.get() } })
    end)

    it("reports a non-table argument without raising", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")

      grammar_vim.setup("anthropic")

      assert.same(
        { { "[grammar_vim] setup(): expected table, got string", vim.log.levels.ERROR, { title = "grammar_vim" } } },
        calls
      )
    end)
  end)

  describe("check()", function()
    it("tells the user the text looks clean", function()
      vim.env.ANTHROPIC_API_KEY = "sk-test-key"
      local reply = vim.json.encode({
        stop_reason = "tool_use",
        content = { { type = "tool_use", name = "report_suggestions", input = { suggestions = {} } } },
      })
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = reply .. "\n__grammar_vim_status__:200", stderr = "" })
        return {}
      end
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "All good." })

      grammar_vim.check({ bufnr = bufnr })
      vim.wait(1000, function()
        return #calls > 1
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] anthropic is checking...", vim.log.levels.INFO, { title = "grammar_vim" } },
        {
          "[grammar_vim] anthropic found nothing to fix; the text looks clean",
          vim.log.levels.INFO,
          { title = "grammar_vim" },
        },
      }, calls)
    end)

    it("refuses to check with a rejected configuration", function()
      vim.g.grammar_vim = { provider = "missing" }
      local spawned = false
      vim.system = function()
        spawned = true
        return {}
      end
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })

      grammar_vim.check({ bufnr = bufnr })
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          {
            "[grammar_vim] invalid configuration: provider missing is not defined in providers; fix it before checking",
            vim.log.levels.ERROR,
            { title = "grammar_vim" },
          },
        },
        false,
      }, { calls, spawned })
    end)

    it("reports a refused check once", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")
      local bufnr = vim.api.nvim_create_buf(false, true)

      grammar_vim.check({ bufnr = bufnr })
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] there is no text to check", vim.log.levels.ERROR, { title = "grammar_vim" } },
      }, calls)
    end)

    it("says nothing is checking when the start is refused", function()
      vim.env.ANTHROPIC_API_KEY = "sk-test-key"
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      require("grammar_vim").setup({ filetypes = { "markdown" } })
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })

      require("grammar_vim").check({ bufnr = bufnr })
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          "[grammar_vim] buffers without a filetype are not in filetypes",
          vim.log.levels.ERROR,
          { title = "grammar_vim" },
        },
      }, calls)
    end)
  end)

  describe("cancel()", function()
    it("says when no check is running", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local bufnr = vim.api.nvim_create_buf(false, true)

      require("grammar_vim").cancel(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] no check is running in this buffer", vim.log.levels.INFO, { title = "grammar_vim" } },
      }, calls)
    end)

    it("confirms that the running check was cancelled", function()
      vim.env.ANTHROPIC_API_KEY = "sk-test-key"
      local spawned = false
      vim.system = function()
        spawned = true
        return { kill = function() end }
      end
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local grammar_vim = require("grammar_vim")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })

      grammar_vim.check({ bufnr = bufnr })
      vim.wait(1000, function()
        return spawned
      end)
      grammar_vim.cancel(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] anthropic is checking...", vim.log.levels.INFO, { title = "grammar_vim" } },
        { "[grammar_vim] check cancelled", vim.log.levels.INFO, { title = "grammar_vim" } },
      }, calls)
    end)
  end)

  describe("clear()", function()
    it("reports a buffer that does not exist", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end

      require("grammar_vim").clear(99999)

      assert.same({
        { "[grammar_vim] buffer 99999 does not exist", vim.log.levels.ERROR, { title = "grammar_vim" } },
      }, calls)
    end)
  end)

  describe("preview()", function()
    it("says when no suggestion is under the cursor", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      vim.api.nvim_win_set_buf(0, bufnr)

      require("grammar_vim").preview()
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] no suggestion under the cursor", vim.log.levels.INFO, { title = "grammar_vim" } },
      }, calls)
    end)
  end)

  describe("apply()", function()
    it("says when no suggestion is under the cursor", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      vim.api.nvim_win_set_buf(0, bufnr)

      require("grammar_vim").apply()
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "[grammar_vim] no suggestion under the cursor", vim.log.levels.INFO, { title = "grammar_vim" } },
      }, calls)
    end)

    it("warns when the suggestion under the cursor has no direct fix", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "It is so." })
      vim.api.nvim_win_set_buf(0, bufnr)
      require("grammar_vim.render").show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 9 },
          original = "It is so.",
          fix = "none",
          message = "Vague.",
        },
      })
      vim.api.nvim_win_set_cursor(0, { 1, 3 })

      require("grammar_vim").apply()
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          "[grammar_vim] this suggestion has no direct fix; dismiss it instead",
          vim.log.levels.WARN,
          { title = "grammar_vim" },
        },
      }, calls)
    end)
  end)

  describe("dismiss()", function()
    it("removes the mark under the cursor without touching the text", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      vim.api.nvim_win_set_buf(0, bufnr)
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
      })
      vim.api.nvim_win_set_cursor(0, { 1, 3 })

      require("grammar_vim").dismiss()
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}),
        calls = calls,
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ lines = { "I has a cat." }, marks = {}, calls = {} }, after)
    end)
  end)

  describe("status()", function()
    it("is empty without a check and names the provider while one runs", function()
      vim.env.ANTHROPIC_API_KEY = "sk-test-key"
      local spawned = false
      vim.system = function()
        spawned = true
        return { kill = function() end }
      end
      vim.notify = function() end
      local grammar_vim = require("grammar_vim")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local idle = grammar_vim.status(bufnr)

      grammar_vim.check({ bufnr = bufnr })
      vim.wait(1000, function()
        return spawned
      end)
      local running = grammar_vim.status(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ "", "grammar: anthropic…" }, { idle, running })
    end)
  end)
end)
