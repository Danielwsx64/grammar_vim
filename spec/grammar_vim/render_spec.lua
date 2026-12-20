-- Extmark details gain fields between Neovim releases, so specs compare the fields the plugin sets.
describe("grammar_vim.render", function()
  describe("show()", function()
    it("highlights each span and puts one sign on each affected line", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat.", "Fine line.", "It are nice." })

      local shown = render.show(bufnr, {
        {
          id = "1",
          category = "engagement",
          range = { start_row = 0, start_col = 8, end_row = 0, end_col = 16 },
          original = "very big",
          message = "Vague.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          replacement = "have",
          message = "Agreement.",
        },
        {
          id = "3",
          category = "false_friend",
          range = { start_row = 2, start_col = 3, end_row = 2, end_col = 6 },
          original = "are",
          replacement = "is",
          message = "Agreement.",
        },
      })
      local marks = vim.tbl_map(function(mark)
        local details = mark[4]
        return {
          row = mark[2],
          col = mark[3],
          end_row = details.end_row,
          end_col = details.end_col,
          hl_group = details.hl_group,
          sign_text = details.sign_text,
          sign_hl_group = details.sign_hl_group,
        }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return string.format("%05d %05d %s", mark_one.row, mark_one.col, mark_one.hl_group or "")
          < string.format("%05d %05d %s", mark_two.row, mark_two.col, mark_two.hl_group or "")
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        3,
        {
          { row = 0, col = 0, sign_text = "● ", sign_hl_group = "GrammarVimSignCorrectness" },
          { row = 0, col = 2, end_row = 0, end_col = 5, hl_group = "GrammarVimCorrectness" },
          { row = 0, col = 8, end_row = 0, end_col = 16, hl_group = "GrammarVimEngagement" },
          { row = 2, col = 0, sign_text = "● ", sign_hl_group = "GrammarVimSignFalseFriend" },
          { row = 2, col = 3, end_row = 2, end_col = 6, hl_group = "GrammarVimFalseFriend" },
        },
      }, { shown, marks })
    end)

    it("replaces the marks of a previous run", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
        original = "has",
        message = "Agreement.",
      }

      render.show(bufnr, { suggestion })
      render.show(bufnr, { suggestion })
      local count = #vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      render.show(bufnr, {})
      local cleared = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 2, {} }, { count, cleared })
    end)

    it("skips suggestions whose text no longer matches", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I have a cat." })

      local shown = render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 5, start_col = 0, end_row = 5, end_col = 3 },
          original = "Gone",
          message = "Deleted line.",
        },
      })
      local marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 0, {} }, { shown, marks })
    end)

    it("replaces only the marks inside the given rows", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "one has", "two has", "three has" })
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 4, end_row = 0, end_col = 7 },
          original = "has",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 7 },
          original = "has",
          message = "Agreement.",
        },
        {
          id = "3",
          category = "correctness",
          range = { start_row = 2, start_col = 6, end_row = 2, end_col = 9 },
          original = "has",
          message = "Agreement.",
        },
      })

      render.show(bufnr, {}, { start_row = 1, end_row = 2 })
      local rows = vim.tbl_map(function(mark)
        return mark[2]
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}))
      table.sort(rows)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 0, 0, 2, 2 }, rows)
    end)
  end)
end)
