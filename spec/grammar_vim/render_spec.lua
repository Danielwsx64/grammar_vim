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
          fix = "none",
          message = "Vague.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
        {
          id = "3",
          category = "false_friend",
          range = { start_row = 2, start_col = 3, end_row = 2, end_col = 6 },
          original = "are",
          fix = "replace",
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
        fix = "none",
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
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 5, start_col = 0, end_row = 5, end_col = 3 },
          original = "Gone",
          fix = "none",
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
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "3",
          category = "correctness",
          range = { start_row = 2, start_col = 6, end_row = 2, end_col = 9 },
          original = "has",
          fix = "none",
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
          fix = "none",
          message = "Vague.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
        {
          id = "3",
          category = "false_friend",
          range = { start_row = 2, start_col = 6, end_row = 2, end_col = 12 },
          original = "actual",
          fix = "replace",
          replacement = "current",
          message = "Means real, not current.",
        },
      }, { virtual_text = "always" })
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
            { "Correctness: have — Agreement.", "GrammarVimVirtualTextCorrectness" },
            { "  " },
            { "Engagement: Vague.", "GrammarVimVirtualTextEngagement" },
          },
          virt_text_pos = "eol",
        },
        {
          row = 2,
          virt_text = { { "False friend: current — Means real, not current.", "GrammarVimVirtualTextFalseFriend" } },
          virt_text_pos = "eol",
        },
      }, lines)
    end)

    it("shows no explanation on the line marks unless virtual text is always", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
        original = "has",
        fix = "none",
        message = "Agreement.",
      }
      local virtual_texts = {}

      for _, mode in ipairs({ "cursor", false }) do
        render.show(bufnr, { suggestion }, { virtual_text = mode })
        local marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true })
        table.insert(
          virtual_texts,
          vim.tbl_map(function(mark)
            return mark[4].virt_text or false
          end, marks)
        )
      end
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { false, false }, { false, false } }, virtual_texts)
    end)

    it("forgets the buffer's suggestions when it is wiped", function()
      local render = require("grammar_vim.render")
      local state = require("grammar_vim.state")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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
      local before = #state.extmark_ids(bufnr)

      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 1, {} }, { before, state.extmark_ids(bufnr) })
    end)
  end)

  describe("show() after unloading", function()
    it("forgets the buffer's suggestions when it is unloaded", function()
      local render = require("grammar_vim.render")
      local state = require("grammar_vim.state")
      local bufnr = vim.api.nvim_create_buf(true, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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

      vim.api.nvim_buf_delete(bufnr, { unload = true, force = true })
      local ids = state.extmark_ids(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, ids)
    end)

    it("strips the explanations of lines outside the rows when virtual text is no longer always", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "one has", "two has" })
      local function suggestion_on(row)
        return {
          id = tostring(row),
          category = "correctness",
          range = { start_row = row, start_col = 4, end_row = row, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        }
      end
      render.show(bufnr, { suggestion_on(0), suggestion_on(1) }, { virtual_text = "always" })

      render.show(bufnr, { suggestion_on(1) }, { rows = { start_row = 1, end_row = 2 }, virtual_text = "cursor" })
      local line_marks = vim.tbl_map(
        function(mark)
          return { mark[2], mark[4].sign_hl_group, mark[4].virt_text or false }
        end,
        vim.tbl_filter(function(mark)
          return mark[4].sign_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { 0, "GrammarVimSignCorrectness", false },
        { 1, "GrammarVimSignCorrectness", false },
      }, line_marks)
    end)
  end)

  describe("clear()", function()
    it("removes every mark and forgets the suggestions", function()
      local render = require("grammar_vim.render")
      local state = require("grammar_vim.state")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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
      local marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      local remembered = state.extmark_ids(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ {}, {} }, { marks, remembered })
    end)

    it("keeps the marks outside the given rows", function()
      local render = require("grammar_vim.render")
      local state = require("grammar_vim.state")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "one has", "two has" })
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 4, end_row = 0, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
      })

      render.clear(bufnr, { start_row = 1, end_row = 2 })
      local rows = vim.tbl_map(function(mark)
        return mark[2]
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}))
      local remembered = vim.tbl_map(function(extmark_id)
        return state.suggestion_for(bufnr, extmark_id).id
      end, state.extmark_ids(bufnr))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { 0, 0 }, { "1" } }, { rows, remembered })
    end)
  end)

  describe("add()", function()
    it("keeps the existing marks and skips suggestions whose text changed", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "one has", "two has" })
      render.add(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 4, end_row = 0, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
      })

      local shown = render.add(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Kept.",
        },
        {
          id = "2",
          category = "clarity",
          range = { start_row = 1, start_col = 0, end_row = 1, end_col = 3 },
          original = "six",
          fix = "none",
          message = "Changed.",
        },
      })
      local marks = vim.tbl_map(function(mark)
        return { mark[2], mark[3], mark[4].hl_group or mark[4].sign_hl_group }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return vim.inspect(mark_one) < vim.inspect(mark_two)
      end)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        1,
        {
          { 0, 0, "GrammarVimSignCorrectness" },
          { 0, 4, "GrammarVimCorrectness" },
          { 1, 0, "GrammarVimSignClarity" },
          { 1, 4, "GrammarVimClarity" },
        },
      }, { shown, marks })
    end)
  end)

  describe("suggestions_at()", function()
    it("returns the suggestion under the position with its current range after an edit", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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

      vim.api.nvim_buf_set_text(bufnr, 0, 0, 0, 0, { "Yes, " })
      local found = render.suggestions_at(bufnr, 0, 8)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 7, end_row = 0, end_col = 10 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
      }, found)
    end)

    it("returns nothing at the end column or outside a span", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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

      local found = { render.suggestions_at(bufnr, 0, 5), render.suggestions_at(bufnr, 0, 0) }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ {}, {} }, found)
    end)

    it("returns overlapping suggestions ordered by column", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "It is very very big." })
      local wide = {
        id = "1",
        category = "clarity",
        range = { start_row = 0, start_col = 6, end_row = 0, end_col = 19 },
        original = "very very big",
        fix = "none",
        message = "Wordy.",
      }
      local narrow = {
        id = "2",
        category = "engagement",
        range = { start_row = 0, start_col = 11, end_row = 0, end_col = 15 },
        original = "very",
        fix = "none",
        message = "Repeated.",
      }
      render.show(bufnr, { narrow, wide })

      local ids = vim.tbl_map(function(suggestion)
        return suggestion.id
      end, render.suggestions_at(bufnr, 0, 12))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ "1", "2" }, ids)
    end)

    it("forgets suggestions whose rows were re-rendered", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "one has", "two has" })
      render.show(bufnr, {
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 4, end_row = 0, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 7 },
          original = "has",
          fix = "none",
          message = "Agreement.",
        },
      })

      render.show(bufnr, {}, { rows = { start_row = 1, end_row = 2 } })
      local found = { #render.suggestions_at(bufnr, 0, 4), #render.suggestions_at(bufnr, 1, 4) }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ 1, 0 }, found)
    end)
  end)

  describe("fresh_suggestions_at()", function()
    it("returns the suggestions under the position whose text still matches", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a big cat." })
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
          range = { start_row = 0, start_col = 8, end_row = 0, end_col = 11 },
          original = "big",
          fix = "replace",
          replacement = "huge",
          message = "Vague.",
        },
      })

      vim.api.nvim_buf_set_text(bufnr, 0, 9, 0, 10, { "o" })
      local found = {
        render.fresh_suggestions_at(bufnr, 0, 3),
        render.fresh_suggestions_at(bufnr, 0, 9),
        render.fresh_suggestions_at(bufnr, 0, 0),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          {
            id = "1",
            category = "correctness",
            range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
            original = "has",
            fix = "replace",
            replacement = "have",
            message = "Agreement.",
          },
        },
        {},
        {},
      }, found)
    end)
  end)

  describe("suggestions()", function()
    it("returns live suggestions in buffer order with their current range", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "She go home." })
      render.show(bufnr, {
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 4, end_row = 1, end_col = 6 },
          original = "go",
          fix = "replace",
          replacement = "goes",
          message = "Agreement.",
        },
        {
          id = "1",
          category = "correctness",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
      }, { virtual_text = "always" })

      vim.api.nvim_buf_set_lines(bufnr, 0, 0, false, { "Title" })
      local found = render.suggestions(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          id = "1",
          category = "correctness",
          range = { start_row = 1, start_col = 2, end_row = 1, end_col = 5 },
          original = "has",
          fix = "replace",
          replacement = "have",
          message = "Agreement.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 2, start_col = 4, end_row = 2, end_col = 6 },
          original = "go",
          fix = "replace",
          replacement = "goes",
          message = "Agreement.",
        },
      }, found)
    end)

    it("skips suggestions whose text was edited or deleted", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat." })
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
          category = "engagement",
          range = { start_row = 0, start_col = 13, end_row = 0, end_col = 16 },
          original = "big",
          fix = "none",
          message = "Plain word.",
        },
      })

      vim.api.nvim_buf_set_text(bufnr, 0, 13, 0, 17, {})
      vim.api.nvim_buf_set_text(bufnr, 0, 2, 0, 5, { "had" })
      local ids = vim.tbl_map(function(suggestion)
        return suggestion.id
      end, render.suggestions(bufnr))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ "2" }, ids)
    end)

    it("returns nothing for a buffer without marks", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)

      local found = render.suggestions(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, found)
    end)
  end)

  describe("is_stale()", function()
    it("is false while the text matches and true once it changed", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
        original = "has",
        fix = "none",
        message = "Agreement.",
      }

      local before = render.is_stale(bufnr, suggestion)
      vim.api.nvim_buf_set_text(bufnr, 0, 2, 0, 5, { "had" })
      local after = render.is_stale(bufnr, suggestion)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ false, true }, { before, after })
    end)

    it("is true once replacing the whole span inverted its range", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 5, end_row = 0, end_col = 2 },
        original = "has",
        fix = "none",
        message = "Agreement.",
      }

      local stale = render.is_stale(bufnr, suggestion)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.are.equal(true, stale)
    end)
  end)

  describe("marks_at()", function()
    it("returns the extmark id and current range of each span under the position", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
        original = "has",
        fix = "replace",
        replacement = "have",
        message = "Agreement.",
      }
      render.show(bufnr, { suggestion })
      vim.api.nvim_buf_set_text(bufnr, 0, 0, 0, 0, { "So " })
      local span_id = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, { 0, 5 }, { 0, 5 }, {})[1][1]

      local marks = { render.marks_at(bufnr, 0, 6), render.marks_at(bufnr, 0, 0) }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      local moved = vim.deepcopy(suggestion)
      moved.range = { start_row = 0, start_col = 5, end_row = 0, end_col = 8 }
      assert.same({ { { extmark_id = span_id, suggestion = moved } }, {} }, marks)
    end)
  end)

  describe("mark_by_id()", function()
    it("returns the span's mark and nil for line marks or unknown ids", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
      local suggestion = {
        id = "1",
        category = "correctness",
        range = { start_row = 0, start_col = 2, end_row = 0, end_col = 5 },
        original = "has",
        fix = "replace",
        replacement = "have",
        message = "Agreement.",
      }
      render.show(bufnr, { suggestion })
      local span_id = render.marks_at(bufnr, 0, 2)[1].extmark_id
      local sign_id = vim.tbl_filter(function(mark)
        return mark[4].sign_text ~= nil
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))[1][1]

      local found = {
        span = render.mark_by_id(bufnr, span_id),
        sign = render.mark_by_id(bufnr, sign_id),
        unknown = render.mark_by_id(bufnr, 9999),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ span = { extmark_id = span_id, suggestion = suggestion } }, found)
    end)
  end)

  describe("remove()", function()
    it("forgets the span and recolours the line's sign from the spans that remain", function()
      local render = require("grammar_vim.render")
      local state = require("grammar_vim.state")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat.", "It are nice." })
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
          fix = "none",
          message = "Vague.",
        },
        {
          id = "3",
          category = "correctness",
          range = { start_row = 1, start_col = 3, end_row = 1, end_col = 6 },
          original = "are",
          fix = "replace",
          replacement = "is",
          message = "Agreement.",
        },
      })
      local removed_id = render.marks_at(bufnr, 0, 2)[1].extmark_id

      render.remove(bufnr, removed_id)
      local marks = vim.tbl_map(function(mark)
        return {
          row = mark[2],
          col = mark[3],
          hl_group = mark[4].hl_group,
          sign_text = mark[4].sign_text,
          sign_hl_group = mark[4].sign_hl_group,
        }
      end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      table.sort(marks, function(mark_one, mark_two)
        return string.format("%05d %05d %s", mark_one.row, mark_one.col, mark_one.hl_group or "")
          < string.format("%05d %05d %s", mark_two.row, mark_two.col, mark_two.hl_group or "")
      end)
      local forgotten = state.suggestion_for(bufnr, removed_id) == nil
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          { row = 0, col = 0, sign_text = "● ", sign_hl_group = "GrammarVimSignEngagement" },
          { row = 0, col = 8, hl_group = "GrammarVimEngagement" },
          { row = 1, col = 0, sign_text = "● ", sign_hl_group = "GrammarVimSignCorrectness" },
          { row = 1, col = 3, hl_group = "GrammarVimCorrectness" },
        },
        true,
      }, { marks, forgotten })
    end)

    it("drops the line's sign with its last span", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat." })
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

      render.remove(bufnr, render.marks_at(bufnr, 0, 2)[1].extmark_id)
      local marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {})
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({}, marks)
    end)

    it("keeps the explanations of the spans that remain when virtual text is always", function()
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat." })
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
          fix = "none",
          message = "Vague.",
        },
      }, { virtual_text = "always" })

      render.remove(bufnr, render.marks_at(bufnr, 0, 2)[1].extmark_id)
      local virtual_texts = vim.tbl_map(
        function(mark)
          return mark[4].virt_text
        end,
        vim.tbl_filter(function(mark)
          return mark[4].sign_text ~= nil
        end, vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, { details = true }))
      )
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { { "Engagement: Vague.", "GrammarVimVirtualTextEngagement" } } }, virtual_texts)
    end)
  end)
end)
