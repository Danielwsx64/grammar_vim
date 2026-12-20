describe("grammar_vim.preview", function()
  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  describe("open()", function()
    it("shows the suggestion under the cursor in a float below it", function()
      local preview = require("grammar_vim.preview")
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

      local winid = preview.open() --[[@as integer]]
      local float_bufnr = vim.api.nvim_win_get_buf(winid)
      local window_config = vim.api.nvim_win_get_config(winid)
      local shown = {
        lines = vim.api.nvim_buf_get_lines(float_bufnr, 0, -1, false),
        highlights = vim.tbl_map(function(mark)
          return { mark[2], mark[3], mark[4].end_col, mark[4].hl_group }
        end, vim.api.nvim_buf_get_extmarks(float_bufnr, render.NAMESPACE, 0, -1, { details = true })),
        floating = window_config.relative ~= "",
        focusable = window_config.focusable,
        entered = vim.api.nvim_get_current_win() == winid,
      }
      vim.api.nvim_win_close(winid, true)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        lines = { "Correctness", "Before: has", "After:  have", "Reason: Agreement." },
        highlights = { { 0, 0, 11, "GrammarVimVirtualTextCorrectness" } },
        floating = true,
        focusable = false,
        entered = false,
      }, shown)
    end)

    it("refuses when nothing or only an edited suggestion is under the cursor", function()
      local preview = require("grammar_vim.preview")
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

      vim.api.nvim_win_set_cursor(0, { 1, 8 })
      local off_mark = { preview.open() }
      vim.api.nvim_buf_set_text(bufnr, 0, 3, 0, 4, { "o" })
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      local on_edited_mark = { preview.open() }
      local windows = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { nil, "no suggestion under the cursor" },
        { nil, "no suggestion under the cursor" },
        {},
      }, { off_mark, on_edited_mark, windows })
    end)

    it("replaces the float when opened again", function()
      local preview = require("grammar_vim.preview")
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

      local first = preview.open()
      local second = preview.open()
      local windows = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      vim.api.nvim_win_close(second --[[@as integer]], true)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { second }, false }, { windows, first == second })
    end)

    it("opens nothing until asked", function()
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
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = bufnr })
      local windows = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, windows)
    end)

    it("closes the float when the cursor moves, insert mode starts or the buffer is left", function()
      local preview = require("grammar_vim.preview")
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

      local closed = vim.tbl_map(function(event)
        local winid = preview.open() --[[@as integer]]
        vim.api.nvim_exec_autocmds(event, { buffer = bufnr })
        return vim.wait(1000, function()
          return not vim.api.nvim_win_is_valid(winid)
        end)
      end, { "CursorMoved", "CursorMovedI", "InsertEnter", "BufLeave" })
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ true, true, true, true }, closed)
    end)
  end)
end)
