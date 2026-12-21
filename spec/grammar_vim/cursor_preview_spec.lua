describe("grammar_vim.cursor_preview", function()
  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  describe("enable()", function()
    it("opens the preview when the cursor rests on a suggestion", function()
      local cursor_preview = require("grammar_vim.cursor_preview")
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
      cursor_preview.enable(bufnr)

      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorHold", { buffer = bufnr })
      local floats = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      local shown = vim.tbl_map(function(winid)
        return vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(winid), 0, -1, false)
      end, floats)
      for _, winid in ipairs(floats) do
        vim.api.nvim_win_close(winid, true)
      end
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "Correctness", "Before: has", "After:  have", "Reason: Agreement." } }, shown)
    end)

    it("opens nothing when the cursor rests off any suggestion", function()
      local cursor_preview = require("grammar_vim.cursor_preview")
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
      cursor_preview.enable(bufnr)

      vim.api.nvim_win_set_cursor(0, { 1, 8 })
      vim.api.nvim_exec_autocmds("CursorHold", { buffer = bufnr })
      local floats = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      for _, winid in ipairs(floats) do
        vim.api.nvim_win_close(winid, true)
      end
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, floats)
    end)

    it("keeps a single autocmd when called twice", function()
      local cursor_preview = require("grammar_vim.cursor_preview")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)

      cursor_preview.enable(bufnr)
      cursor_preview.enable(bufnr)
      local group = vim.api.nvim_create_augroup(render.AUGROUP, { clear = false })
      local autocmds = vim.api.nvim_get_autocmds({ group = group, buffer = bufnr, event = "CursorHold" })
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.are.equal(1, #autocmds)
    end)
  end)

  describe("disable()", function()
    it("stops opening the preview", function()
      local cursor_preview = require("grammar_vim.cursor_preview")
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
      cursor_preview.enable(bufnr)

      cursor_preview.disable(bufnr)
      vim.api.nvim_win_set_cursor(0, { 1, 3 })
      vim.api.nvim_exec_autocmds("CursorHold", { buffer = bufnr })
      local floats = vim.tbl_filter(function(winid)
        return vim.api.nvim_win_get_config(winid).relative ~= ""
      end, vim.api.nvim_list_wins())
      for _, winid in ipairs(floats) do
        vim.api.nvim_win_close(winid, true)
      end
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, floats)
    end)

    it("ignores a buffer that is gone", function()
      local cursor_preview = require("grammar_vim.cursor_preview")

      assert.same({}, { cursor_preview.disable(99999) })
    end)
  end)

  describe("is_enabled()", function()
    it("follows enable and disable, and is false for a deleted buffer", function()
      local cursor_preview = require("grammar_vim.cursor_preview")
      local bufnr = vim.api.nvim_create_buf(false, true)

      local before = cursor_preview.is_enabled(bufnr)
      cursor_preview.enable(bufnr)
      local enabled = cursor_preview.is_enabled(bufnr)
      cursor_preview.disable(bufnr)
      local disabled = cursor_preview.is_enabled(bufnr)
      cursor_preview.enable(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })
      local deleted = cursor_preview.is_enabled(bufnr)

      assert.same({ false, true, false, false }, { before, enabled, disabled, deleted })
    end)
  end)
end)
