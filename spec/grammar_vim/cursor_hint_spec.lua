describe("grammar_vim.cursor_hint", function()
  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  describe("refresh()", function()
    it("shows the explanation of the span under the cursor", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "Fine." })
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

      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      local hints = vim.tbl_map(
        function(mark)
          return { mark[2], mark[4].virt_text, mark[4].virt_text_pos }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].virt_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same(
        { { 0, { { "Correctness: have — Agreement.", "GrammarVimVirtualTextCorrectness" } }, "eol" } },
        hints
      )
    end)

    it("shows only the suggestion under the cursor when a line has two", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat." })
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
        {
          id = "2",
          category = "engagement",
          range = { start_row = 0, start_col = 8, end_row = 0, end_col = 16 },
          original = "very big",
          fix = "replace",
          replacement = "huge",
          message = "Vague.",
        },
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)

      vim.api.nvim_win_set_cursor(0, { 1, 10 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      local hints = vim.tbl_map(
        function(mark)
          return mark[4].virt_text
        end,
        vim.tbl_filter(function(mark)
          return mark[4].virt_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { "Engagement: huge — Vague.", "GrammarVimVirtualTextEngagement" } } }, hints)
    end)

    it("hides the explanation when the cursor leaves the span", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)

      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      vim.api.nvim_win_set_cursor(0, { 1, 8 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      local hints = vim.tbl_filter(function(mark)
        return mark[4].virt_text ~= nil
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, hints)
    end)

    it("hides the explanation of a span whose text changed", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })

      vim.api.nvim_buf_set_text(bufnr, 0, 3, 0, 4, { "i" })
      vim.api.nvim_exec_autocmds("TextChanged", { buffer = bufnr })
      local hints = vim.tbl_filter(function(mark)
        return mark[4].virt_text ~= nil
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, hints)
    end)

    it("hides the explanation when insert mode starts", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })

      vim.api.nvim_exec_autocmds("InsertEnter", { buffer = bufnr })
      local hints = vim.tbl_filter(function(mark)
        return mark[4].virt_text ~= nil
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, hints)
    end)
  end)

  describe("enable()", function()
    it("hides the explanation when leaving the buffer and shows it again on return", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      local function hint_count()
        return #vim.tbl_filter(function(mark)
          return mark[4].virt_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      end
      local counts = {}

      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      table.insert(counts, hint_count())
      vim.api.nvim_exec_autocmds("BufLeave", { buffer = bufnr })
      table.insert(counts, hint_count())
      vim.api.nvim_exec_autocmds("BufEnter", { buffer = bufnr })
      table.insert(counts, hint_count())
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 1, 0, 1 }, counts)
    end)
  end)

  describe("disable()", function()
    it("removes the buffer's autocmds and the explanation", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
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
      }, { virtual_text = "cursor" })
      cursor_hint.enable(bufnr)
      cursor_hint.enable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      cursor_hint.refresh(bufnr)
      local enabled_events = vim.tbl_map(function(autocmd)
        return autocmd.event
      end, vim.api.nvim_get_autocmds({ group = "GrammarVim", buffer = bufnr }))
      table.sort(enabled_events)

      cursor_hint.disable(bufnr)
      local remaining_events = vim.tbl_map(function(autocmd)
        return autocmd.event
      end, vim.api.nvim_get_autocmds({ group = "GrammarVim", buffer = bufnr }))
      table.sort(remaining_events)
      local hints = vim.tbl_filter(function(mark)
        return mark[4].virt_text ~= nil
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          "BufEnter",
          "BufLeave",
          "BufUnload",
          "BufWipeout",
          "CursorMoved",
          "InsertEnter",
          "InsertLeave",
          "TextChanged",
        },
        { "BufUnload", "BufWipeout" },
        {},
      }, { enabled_events, remaining_events, hints })
    end)
  end)

  describe("is_enabled()", function()
    it("follows enable and disable, and is false for a gone buffer", function()
      local cursor_hint = require("grammar_vim.cursor_hint")
      local bufnr = vim.api.nvim_create_buf(false, true)

      local before = cursor_hint.is_enabled(bufnr)
      cursor_hint.enable(bufnr)
      local enabled = cursor_hint.is_enabled(bufnr)
      cursor_hint.disable(bufnr)
      local disabled = cursor_hint.is_enabled(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })
      local gone = cursor_hint.is_enabled(bufnr)

      assert.same({ false, true, false, false }, { before, enabled, disabled, gone })
    end)
  end)
end)
