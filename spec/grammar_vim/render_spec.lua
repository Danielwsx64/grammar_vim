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

      render.show(bufnr, {}, { rows = { start_row = 1, end_row = 2 } })
      local rows = vim.tbl_map(function(mark)
        return mark[2]
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}))
      table.sort(rows)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 0, 0, 2, 2 }, rows)
    end)

    it("shows each explanation at the end of its line, ordered by column", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat.", "Fine line.", "It is actual." })

      render.show(bufnr, {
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
          range = { start_row = 2, start_col = 6, end_row = 2, end_col = 12 },
          original = "actual",
          replacement = "current",
          message = "Means real, not current.",
        },
      }, { virtual_text = true })
      local lines = vim.tbl_map(
        function(mark)
          return { row = mark[2], virt_text = mark[4].virt_text, virt_text_pos = mark[4].virt_text_pos }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].sign_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      table.sort(lines, function(line_one, line_two)
        return line_one.row < line_two.row
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          row = 0,
          virt_text = {
            { "Correctness: Agreement.", "GrammarVimVirtualTextCorrectness" },
            { "  " },
            { "Engagement: Vague.", "GrammarVimVirtualTextEngagement" },
          },
          virt_text_pos = "eol",
        },
        {
          row = 2,
          virt_text = { { "False friend: Means real, not current.", "GrammarVimVirtualTextFalseFriend" } },
          virt_text_pos = "eol",
        },
      }, lines)
    end)

    it("shows no explanation when virtual text is off", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })

      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          message = "Agreement.",
        },
      }, { virtual_text = false })
      local virtual_texts = vim.tbl_map(function(mark)
        return mark[4].virt_text or false
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ false, false }, virtual_texts)
    end)

    it("replaces control characters in an explanation", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })

      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          message = "Verb\tagreement\r.",
        },
      }, { virtual_text = true })
      local virtual_texts = vim.tbl_map(
        function(mark)
          return mark[4].virt_text
        end,
        vim.tbl_filter(function(mark)
          return mark[4].sign_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { "Correctness: Verb agreement .", "GrammarVimVirtualTextCorrectness" } } }, virtual_texts)
    end)
  end)
end)
