local ANTHROPIC_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = {
    {
      type = "tool_use",
      name = "report_suggestions",
      input = {
        suggestions = {
          { line = 1, original = "has", replacement = "have", category = "correctness", message = "Agreement." },
          { line = 2, original = "very big", replacement = "huge", category = "engagement", message = "Vague." },
        },
      },
    },
  },
}) .. "\n__grammar_vim_status__:200"

local EMPTY_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = { { type = "tool_use", name = "report_suggestions", input = { suggestions = {} } } },
}) .. "\n__grammar_vim_status__:200"

describe("grammar_vim.check", function()
  local original_system = vim.system

  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
    vim.g.grammar_vim = nil
    vim.env.ANTHROPIC_API_KEY = "sk-test-key"
  end)

  after_each(function()
    vim.system = original_system
    vim.env.ANTHROPIC_API_KEY = nil
  end)

  describe("start()", function()
    it("sends the buffer and marks every suggestion", function()
      local requests = {}
      vim.system = function(command, opts, on_exit)
        table.insert(requests, { url = command[#command], body = vim.json.decode(opts.stdin) })
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      local outcome

      local started = {
        check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
          outcome = { ... }
        end),
      }
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      -- Full extmark details are covered in render_spec; here only the placement matters.
      local marks = vim.tbl_map(function(mark)
        return { mark[2], mark[3], mark[4].hl_group or mark[4].sign_hl_group }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return vim.inspect(mark_one) < vim.inspect(mark_two)
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        started = { true },
        outcome = { nil, 2 },
        url = "https://api.anthropic.com/v1/messages",
        user = "Review this text:\n\n1| I has a cat.\n2| It is very big.",
        marks = {
          { 0, 0, "GrammarVimSignCorrectness" },
          { 0, 2, "GrammarVimCorrectness" },
          { 1, 0, "GrammarVimSignEngagement" },
          { 1, 6, "GrammarVimEngagement" },
        },
      }, {
        started = started,
        outcome = outcome,
        url = requests[1].url,
        user = requests[1].body.messages[1].content,
        marks = marks,
      })
    end)

    it("reports zero suggestions for clean text", function()
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = EMPTY_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "All good." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ nil, 0 }, outcome)
    end)

    it("neither asks for nor marks disabled categories", function()
      local requests = {}
      vim.system = function(command, opts, on_exit)
        table.insert(requests, { url = command[#command], body = vim.json.decode(opts.stdin) })
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local config = require("grammar_vim.config")
      local render = require("grammar_vim.render")
      config.apply({ categories = { "correctness" } })
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      local outcome

      check.start(bufnr, config.get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local span_marks = vim.tbl_map(
        function(mark)
          return { mark[2], mark[3], mark[4].hl_group }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].hl_group ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        outcome = { nil, 1 },
        enum = { "correctness" },
        span_marks = { { 0, 2, "GrammarVimCorrectness" } },
      }, {
        outcome = outcome,
        enum = requests[1].body.tools[1].input_schema.properties.suggestions.items.properties.category.enum,
        span_marks = span_marks,
      })
    end)

    it("marks a spelling slip, a wordy sentence and a false friend as three explained suggestions", function()
      local reply = vim.json.encode({
        stop_reason = "tool_use",
        content = {
          {
            type = "tool_use",
            name = "report_suggestions",
            input = {
              suggestions = {
                {
                  line = 1,
                  original = "recieved",
                  replacement = "received",
                  category = "correctness",
                  message = "Spelling.",
                },
                {
                  line = 2,
                  original = "in order to be able to",
                  replacement = "to",
                  category = "clarity",
                  message = "Wordy.",
                },
                {
                  line = 3,
                  original = "eventually",
                  replacement = "possibly",
                  category = "false_friend",
                  message = "Eventually means in the end, not possibly.",
                },
              },
            },
          },
        },
      }) .. "\n__grammar_vim_status__:200"
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = reply, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      require("grammar_vim").setup({ virtual_text = "always" })
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
        "I recieved your letter.",
        "I write in order to be able to answer you.",
        "We could eventually meet next week.",
      })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local explanations = vim.tbl_map(
        function(mark)
          return { mark[2], mark[4].virt_text }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].sign_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      table.sort(explanations, function(explanation_one, explanation_two)
        return explanation_one[1] < explanation_two[1]
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        outcome = { nil, 3 },
        explanations = {
          { 0, { { "Correctness: received — Spelling.", "GrammarVimVirtualTextCorrectness" } } },
          { 1, { { "Clarity: to — Wordy.", "GrammarVimVirtualTextClarity" } } },
          {
            2,
            {
              {
                "False friend: possibly — Eventually means in the end, not possibly.",
                "GrammarVimVirtualTextFalseFriend",
              },
            },
          },
        },
      }, { outcome = outcome, explanations = explanations })
    end)

    it("shows the explanation under the cursor when the reply arrives", function()
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      vim.api.nvim_win_set_buf(0, bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local explanations = vim.tbl_map(
        function(mark)
          return { mark[2], mark[4].virt_text }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].virt_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        outcome = { nil, 2 },
        explanations = { { 0, { { "Correctness: have — Agreement.", "GrammarVimVirtualTextCorrectness" } } } },
      }, { outcome = outcome, explanations = explanations })
    end)

    it("explains a rejected key without revealing it", function()
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = "denied\n__grammar_vim_status__:401", stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same(
        { "anthropic rejected the API key (HTTP 401); check environment variable ANTHROPIC_API_KEY" },
        outcome
      )
    end)

    it("reports a missing key before sending anything", function()
      vim.env.ANTHROPIC_API_KEY = nil
      local spawned = false
      vim.system = function()
        spawned = true
        return {}
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "API key for anthropic: ANTHROPIC_API_KEY is not set; export it or set api_key_cmd" },
        false,
      }, { outcome, spawned })
    end)

    it("stops the running check and keeps only the newest result", function()
      local killed = {}
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        if not pending_exit then
          pending_exit = on_exit
          return {
            kill = function(_self, signal)
              table.insert(killed, signal)
              on_exit({ code = 0, signal = signal, stdout = "", stderr = "" })
            end,
          }
        end
        on_exit({ code = 0, signal = 0, stdout = EMPTY_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local outcomes = {}

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        table.insert(outcomes, { "first", ... })
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        table.insert(outcomes, { "second", ... })
      end)
      vim.wait(1000, function()
        return #outcomes > 0
      end)
      vim.wait(200, function()
        return #outcomes > 1
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { 15 }, { { "second", nil, 0 } } }, { killed, outcomes })
    end)

    it("drops the reply of a buffer that was closed", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return {}
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local called = false

      check.start(bufnr, require("grammar_vim.config").get(), nil, function()
        called = true
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })
      pending_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
      vim.wait(200, function()
        return called
      end)

      assert.are.equal(false, called)
    end)

    it("reads the key from api_key_cmd", function()
      local commands = {}
      vim.system = function(command, opts, on_exit)
        table.insert(commands, command[1])
        if command[1] == "echo" then
          on_exit({ code = 0, signal = 0, stdout = "sk-from-command\n", stderr = "" })
          return {}
        end
        local config_path = command[vim.fn.index(command, "--config") + 2]
        table.insert(commands, vim.fn.readfile(config_path)[3])
        on_exit({ code = 0, signal = 0, stdout = EMPTY_REPLY, stderr = "" })
        return { opts = opts }
      end
      require("grammar_vim").setup({ providers = { anthropic = { api_key_cmd = { "echo", "unused" } } } })
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "echo", "curl", 'header = "x-api-key: sk-from-command"' }, { nil, 0 } }, { commands, outcome })
    end)

    it("refuses a buffer without text", function()
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "", "  " })

      local result = { check.start(bufnr, require("grammar_vim.config").get(), nil, function() end) }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ nil, "there is no text to check" }, result)
    end)

    it("checks with ollama without resolving a key", function()
      local calls = {}
      vim.system = function(command, opts, on_exit)
        local config_path = command[vim.fn.index(command, "--config") + 2]
        table.insert(calls, { url = command[#command], config = vim.fn.readfile(config_path) })
        local reply = vim.json.encode({
          done = true,
          message = {
            content = vim.json.encode({
              suggestions = {
                { line = 1, original = "has", replacement = "have", category = "correctness", message = "Agreement." },
              },
            }),
          },
        })
        on_exit({ code = 0, signal = 0, stdout = reply .. "\n__grammar_vim_status__:200", stderr = "" })
        return { opts = opts }
      end
      require("grammar_vim").setup({ provider = "ollama" })
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { { url = "http://localhost:11434/api/chat", config = { 'header = "content-type: application/json"' } } },
        { nil, 1 },
      }, { calls, outcome })
    end)

    it("sends only the selected lines and keeps marks outside them", function()
      local bodies = {}
      vim.system = function(_command, opts, on_exit)
        table.insert(bodies, vim.json.decode(opts.stdin).messages[1].content)
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Intro has.", "I has a cat.", "It is very big.", "Outro." })
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 9 },
          original = "has",
          message = "Kept.",
        },
        {
          id = "2",
          category = "delivery",
          range = { start_row = 2, start_col = 0, end_row = 2, end_col = 2 },
          original = "It",
          message = "Replaced.",
        },
      })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), { line1 = 2, line2 = 3 }, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      -- Full extmark details are covered in render_spec; here only the placement matters.
      local marks = vim.tbl_map(function(mark)
        return { mark[2], mark[3], mark[4].hl_group or mark[4].sign_hl_group }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return vim.inspect(mark_one) < vim.inspect(mark_two)
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        outcome = { nil, 2 },
        bodies = { "Review this text:\n\n1| I has a cat.\n2| It is very big." },
        marks = {
          { 0, 0, "GrammarVimSignClarity" },
          { 0, 6, "GrammarVimClarity" },
          { 1, 0, "GrammarVimSignCorrectness" },
          { 1, 2, "GrammarVimCorrectness" },
          { 2, 0, "GrammarVimSignEngagement" },
          { 2, 6, "GrammarVimEngagement" },
        },
      }, { outcome = outcome, bodies = bodies, marks = marks })
    end)

    it("refuses a filetype outside the filter without sending anything", function()
      local spawned = false
      vim.system = function()
        spawned = true
        return {}
      end
      require("grammar_vim").setup({ filetypes = { "markdown", "text" } })
      local check = require("grammar_vim.check")
      local lua_buffer = vim.api.nvim_create_buf(false, true)
      local plain_buffer = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(lua_buffer, 0, -1, false, { "local x = 1" })
      vim.api.nvim_buf_set_lines(plain_buffer, 0, -1, false, { "Text." })
      vim.bo[lua_buffer].filetype = "lua"

      local results = {
        { check.start(lua_buffer, require("grammar_vim.config").get(), nil, function() end) },
        { check.start(plain_buffer, require("grammar_vim.config").get(), nil, function() end) },
      }
      vim.api.nvim_buf_delete(lua_buffer, { force = true })
      vim.api.nvim_buf_delete(plain_buffer, { force = true })

      assert.same({
        {
          { nil, "filetype lua is not in filetypes" },
          { nil, "buffers without a filetype are not in filetypes" },
        },
        false,
      }, { results, spawned })
    end)
  end)
end)
