local ANTHROPIC_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = {
    {
      type = "tool_use",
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
            line = 2,
            original = "very big",
            fix = "replace",
            replacement = "huge",
            category = "engagement",
            message = "Vague.",
          },
        },
      },
    },
  },
}) .. "\n__grammar_vim_status__:200"

local EMPTY_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = { { type = "tool_use", name = "report_suggestions", input = { suggestions = {} } } },
}) .. "\n__grammar_vim_status__:200"

local FIRST_CHUNK_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = {
    {
      type = "tool_use",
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
        },
      },
    },
  },
}) .. "\n__grammar_vim_status__:200"

local SECOND_CHUNK_REPLY = vim.json.encode({
  stop_reason = "tool_use",
  content = {
    {
      type = "tool_use",
      name = "report_suggestions",
      input = {
        suggestions = {
          {
            line = 1,
            original = "very big",
            fix = "replace",
            replacement = "huge",
            category = "engagement",
            message = "Vague.",
          },
        },
      },
    },
  },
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
                  fix = "replace",
                  replacement = "received",
                  category = "correctness",
                  message = "Spelling.",
                },
                {
                  line = 2,
                  original = "in order to be able to",
                  fix = "replace",
                  replacement = "to",
                  category = "clarity",
                  message = "Wordy.",
                },
                {
                  line = 3,
                  original = "eventually",
                  fix = "replace",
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
        return { kill = function() end }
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
          fix = "none",
          message = "Kept.",
        },
        {
          id = "2",
          category = "delivery",
          range = { start_row = 2, start_col = 0, end_row = 2, end_col = 2 },
          original = "It",
          fix = "none",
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

    it("stops the first check when its buffer is wiped", function()
      local killed = {}
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return {
          kill = function(_self, signal)
            table.insert(killed, signal)
          end,
        }
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })

      check.start(bufnr, require("grammar_vim.config").get(), nil, function() end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 15 }, killed)
    end)

    it("drops the reply of an unloaded buffer without reporting it", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return { kill = function() end }
      end
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(true, false)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local called = false

      check.start(bufnr, require("grammar_vim.config").get(), nil, function()
        called = true
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      vim.api.nvim_buf_delete(bufnr, { unload = true, force = true })
      pending_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
      vim.wait(200, function()
        return called
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.are.equal(false, called)
    end)

    it("announces its status when it starts and when it finishes", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return {}
      end
      local check = require("grammar_vim.check")
      local status = require("grammar_vim.status")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "All good." })
      local announced = {}
      local autocmd_id = vim.api.nvim_create_autocmd("User", {
        pattern = "GrammarVimStatus",
        callback = function(event)
          table.insert(announced, { event.data.bufnr == bufnr, status.line(bufnr) })
        end,
      })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      pending_exit({ code = 0, signal = 0, stdout = EMPTY_REPLY, stderr = "" })
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      vim.api.nvim_del_autocmd(autocmd_id)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { true, "grammar: anthropic…" }, { true, "" } }, { nil, 0 } }, { announced, outcome })
    end)

    it("keeps the buffer editable and drops suggestions whose text changed during the check", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return {}
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      vim.api.nvim_buf_set_lines(bufnr, 0, 1, false, { "I have a cat." })
      pending_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local marks = vim.tbl_map(function(mark)
        return { mark[2], mark[3], mark[4].hl_group or mark[4].sign_hl_group }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        outcome = { nil, 1 },
        lines = { "I have a cat.", "It is very big." },
        marks = { { 1, 0, "GrammarVimSignEngagement" }, { 1, 6, "GrammarVimEngagement" } },
      }, { outcome = outcome, lines = lines, marks = marks })
    end)

    it("sends long text one chunk at a time and marks each chunk as its reply arrives", function()
      local requests = {}
      vim.system = function(_command, opts, on_exit)
        table.insert(requests, { user = vim.json.decode(opts.stdin).messages[1].content, on_exit = on_exit })
        return {}
      end
      require("grammar_vim").setup({ chunk_size = 14 })
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local status = require("grammar_vim.status")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "", "It is very big." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return #requests == 1
      end)
      local first_status = status.line(bufnr)
      requests[1].on_exit({ code = 0, signal = 0, stdout = FIRST_CHUNK_REPLY, stderr = "" })
      vim.wait(1000, function()
        return #requests == 2
      end)
      local marks_after_first = #vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      local second_status = status.line(bufnr)
      requests[2].on_exit({ code = 0, signal = 0, stdout = SECOND_CHUNK_REPLY, stderr = "" })
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local marks = vim.tbl_map(function(mark)
        return { mark[2], mark[3], mark[4].hl_group or mark[4].sign_hl_group }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return vim.inspect(mark_one) < vim.inspect(mark_two)
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        users = { "Review this text:\n\n1| I has a cat.\n2| ", "Review this text:\n\n1| It is very big." },
        statuses = { "grammar: anthropic 1/2", "grammar: anthropic 2/2" },
        marks_after_first = 2,
        outcome = { nil, 2 },
        marks = {
          { 0, 0, "GrammarVimSignCorrectness" },
          { 0, 2, "GrammarVimCorrectness" },
          { 2, 0, "GrammarVimSignEngagement" },
          { 2, 6, "GrammarVimEngagement" },
        },
      }, {
        users = { requests[1].user, requests[2].user },
        statuses = { first_status, second_status },
        marks_after_first = marks_after_first,
        outcome = outcome,
        marks = marks,
      })
    end)

    it("stops at the first failing chunk and reports it once", function()
      local requests = 0
      vim.system = function(_command, _opts, on_exit)
        requests = requests + 1
        on_exit({ code = 0, signal = 0, stdout = "busy\n__grammar_vim_status__:529", stderr = "" })
        return {}
      end
      require("grammar_vim").setup({ chunk_size = 14 })
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "", "It is very big." })
      local outcomes = {}

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        table.insert(outcomes, { ... })
      end)
      vim.wait(1000, function()
        return #outcomes > 0
      end)
      vim.wait(200, function()
        return #outcomes > 1
      end)
      local progress = require("grammar_vim.state").progress(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 1, 1, nil }, { requests, #outcomes, progress })
    end)

    it("replaces the marks of a previous chunked check", function()
      local replies = { FIRST_CHUNK_REPLY, SECOND_CHUNK_REPLY, FIRST_CHUNK_REPLY, SECOND_CHUNK_REPLY }
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = table.remove(replies, 1), stderr = "" })
        return {}
      end
      require("grammar_vim").setup({ chunk_size = 14 })
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "", "It is very big." })
      local outcomes = {}
      local mark_counts = {}

      for _ = 1, 2 do
        check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
          table.insert(outcomes, { ... })
        end)
        vim.wait(1000, function()
          return #outcomes == #mark_counts + 1
        end)
        table.insert(mark_counts, #vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}))
      end
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { nil, 2 }, { nil, 2 } }, { 4, 4 } }, { outcomes, mark_counts })
    end)
  end)

  describe("start() when curl is killed from outside", function()
    it("ends the check without reporting it", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return {}
      end
      local check = require("grammar_vim.check")
      local status = require("grammar_vim.status")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Text." })
      local called = false

      check.start(bufnr, require("grammar_vim.config").get(), nil, function()
        called = true
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      pending_exit({ code = 0, signal = 9, stdout = "", stderr = "" })
      vim.wait(1000, function()
        return status.line(bufnr) == ""
      end)
      local line = status.line(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ "", false }, { line, called })
    end)
  end)

  describe("cancel()", function()
    it("stops the running check without reporting it or sending the next chunk", function()
      local requests = 0
      local killed = {}
      vim.system = function(_command, _opts, on_exit)
        requests = requests + 1
        return {
          kill = function(_self, signal)
            table.insert(killed, signal)
            on_exit({ code = 0, signal = signal, stdout = "", stderr = "" })
          end,
        }
      end
      require("grammar_vim").setup({ chunk_size = 14 })
      local check = require("grammar_vim.check")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "", "It is very big." })
      local called = false

      check.start(bufnr, require("grammar_vim.config").get(), nil, function()
        called = true
      end)
      vim.wait(1000, function()
        return requests == 1
      end)
      local cancelled = { check.cancel(bufnr), check.cancel(bufnr) }
      vim.wait(200, function()
        return called or requests > 1
      end)
      local line = require("grammar_vim.status").line(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true, false }, { 15 }, 1, false, "" }, { cancelled, killed, requests, called, line })
    end)
  end)

  describe("start() with preview", function()
    it("opens the preview on cursor rest when preview is cursor", function()
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local cursor_preview = require("grammar_vim.cursor_preview")
      local bufnr = vim.api.nvim_create_buf(false, true)
      require("grammar_vim").setup({ preview = "cursor" })
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local enabled = cursor_preview.is_enabled(bufnr)
      check.clear(bufnr)
      local enabled_after_clear = cursor_preview.is_enabled(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { nil, 2 }, true, false }, { outcome, enabled, enabled_after_clear })
    end)

    it("leaves the preview on demand by default", function()
      vim.system = function(_command, _opts, on_exit)
        on_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
        return {}
      end
      local check = require("grammar_vim.check")
      local cursor_preview = require("grammar_vim.cursor_preview")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      local outcome

      check.start(bufnr, require("grammar_vim.config").get(), nil, function(...)
        outcome = { ... }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)
      local enabled = cursor_preview.is_enabled(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { nil, 2 }, false }, { outcome, enabled })
    end)
  end)

  describe("clear()", function()
    it("removes every mark and stops the running check", function()
      local pending_exit
      vim.system = function(_command, _opts, on_exit)
        pending_exit = on_exit
        return { kill = function() end }
      end
      local check = require("grammar_vim.check")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "It is very big." })
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
      })
      local called = false

      check.start(bufnr, require("grammar_vim.config").get(), nil, function()
        called = true
      end)
      vim.wait(1000, function()
        return pending_exit ~= nil
      end)
      local cleared = { check.clear(bufnr) }
      pending_exit({ code = 0, signal = 0, stdout = ANTHROPIC_REPLY, stderr = "" })
      vim.wait(200, function()
        return called
      end)
      local marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true }, {}, false }, { cleared, marks, called })
    end)

    it("refuses a buffer that does not exist", function()
      local check = require("grammar_vim.check")

      assert.same({ nil, "buffer 99999 does not exist" }, { check.clear(99999) })
    end)
  end)
end)
