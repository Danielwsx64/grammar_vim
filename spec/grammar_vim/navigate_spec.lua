describe("grammar_vim.navigate", function()
  local original_notify = vim.notify

  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  after_each(function()
    vim.notify = original_notify
  end)

  describe("target()", function()
    it("moves to the nearest stop strictly after or before the cursor", function()
      local navigate = require("grammar_vim.navigate")
      local stops = { { row = 0, col = 2 }, { row = 0, col = 8 }, { row = 2, col = 0 } }

      assert.same({
        { row = 0, col = 8 },
        { row = 0, col = 2 },
        { row = 2, col = 0 },
        { row = 0, col = 2 },
        { row = 0, col = 8 },
        { row = 0, col = 8 },
      }, {
        navigate.target(stops, { row = 0, col = 5 }, "next", true),
        navigate.target(stops, { row = 0, col = 5 }, "prev", true),
        navigate.target(stops, { row = 0, col = 8 }, "next", true),
        navigate.target(stops, { row = 0, col = 8 }, "prev", true),
        navigate.target(stops, { row = 0, col = 3 }, "next", true),
        navigate.target(stops, { row = 1, col = 0 }, "prev", true),
      })
    end)

    it("skips stops that share the cursor position", function()
      local navigate = require("grammar_vim.navigate")
      local stops = { { row = 0, col = 2 }, { row = 0, col = 2 }, { row = 0, col = 9 } }

      assert.same({ { row = 0, col = 9 }, { row = 0, col = 2 } }, {
        navigate.target(stops, { row = 0, col = 2 }, "next", false),
        navigate.target(stops, { row = 0, col = 9 }, "prev", false),
      })
    end)

    it("wraps around the ends only when wrap is set", function()
      local navigate = require("grammar_vim.navigate")
      local stops = { { row = 0, col = 2 }, { row = 3, col = 1 } }

      assert.same({ { row = 0, col = 2 }, { row = 3, col = 1 }, nil, nil }, {
        navigate.target(stops, { row = 3, col = 1 }, "next", true),
        navigate.target(stops, { row = 0, col = 0 }, "prev", true),
        navigate.target(stops, { row = 3, col = 1 }, "next", false),
        navigate.target(stops, { row = 0, col = 0 }, "prev", false),
      })
    end)

    it("stays on a single stop when wrapping from it", function()
      local navigate = require("grammar_vim.navigate")
      local stops = { { row = 1, col = 4 } }

      assert.same({ { row = 1, col = 4 }, { row = 1, col = 4 } }, {
        navigate.target(stops, { row = 1, col = 4 }, "next", true),
        navigate.target(stops, { row = 1, col = 4 }, "prev", true),
      })
    end)

    it("finds nothing without stops", function()
      local navigate = require("grammar_vim.navigate")

      assert.same({ nil, nil }, {
        navigate.target({}, { row = 0, col = 0 }, "next", true),
        navigate.target({}, { row = 0, col = 0 }, "prev", true),
      })
    end)
  end)

  describe("jump()", function()
    it("visits every live suggestion in order and wraps around", function()
      local navigate = require("grammar_vim.navigate")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat.", "She go home." })
      vim.api.nvim_win_set_buf(0, bufnr)
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "clarity",
          range = { start_row = 0, start_col = 8, end_row = 0, end_col = 12 },
          original = "very",
          fix = "none",
          message = "Weak intensifier.",
        },
        {
          id = "3",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 6 },
          original = "go",
          fix = "none",
          message = "Agreement.",
        },
      })
      vim.api.nvim_buf_set_text(bufnr, 0, 8, 0, 12, { "so" })
      vim.api.nvim_buf_set_lines(bufnr, 0, 0, false, { "Title" })
      vim.api.nvim_win_set_cursor(0, { 1, 0 })

      local visited = {}
      for _ = 1, 3 do
        navigate.jump("next")
        table.insert(visited, vim.api.nvim_win_get_cursor(0))
      end
      navigate.jump("prev")
      table.insert(visited, vim.api.nvim_win_get_cursor(0))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { 2, 2 }, { 3, 4 }, { 2, 2 }, { 3, 4 } }, visited)
    end)

    it("stays put and reports at the end when wrap is off", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      require("grammar_vim.config").apply({ wrap = false })
      local navigate = require("grammar_vim.navigate")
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
          fix = "none",
          message = "Agreement.",
        },
      })
      vim.api.nvim_win_set_cursor(0, { 1, 2 })

      local moved = { navigate.jump("next"), navigate.jump("prev") }
      local cursor = vim.api.nvim_win_get_cursor(0)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { false, false },
        { 1, 2 },
        {
          { "[grammar_vim] no more suggestions", vim.log.levels.INFO, { title = "grammar_vim" } },
          { "[grammar_vim] no more suggestions", vim.log.levels.INFO, { title = "grammar_vim" } },
        },
      }, { moved, cursor, calls })
    end)

    it("reports when the buffer has no suggestions left", function()
      local calls = {}
      vim.notify = function(...)
        table.insert(calls, { ... })
      end
      local navigate = require("grammar_vim.navigate")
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
          fix = "none",
          message = "Agreement.",
        },
      })
      render.clear(bufnr)

      local moved = navigate.jump("prev")
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        false,
        { { "[grammar_vim] no suggestions in this buffer", vim.log.levels.INFO, { title = "grammar_vim" } } },
      }, { moved, calls })
    end)

    it("shows the explanation of the suggestion it lands on", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
      local navigate = require("grammar_vim.navigate")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 0 })

      navigate.jump("next")
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      local hints = vim
        .iter(vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
        :map(function(mark)
          return mark[4].virt_text
        end)
        :totable()
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { "Correctness: have — Agreement.", "GrammarVimVirtualTextCorrectness" } } }, hints)
    end)
  end)
end)
