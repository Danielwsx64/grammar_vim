describe("grammar_vim.cursor_action", function()
  local original_select = vim.ui.select

  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  after_each(function()
    vim.ui.select = original_select
  end)

  describe("apply()", function()
    it("applies the only suggestion under the position without asking", function()
      local asked = false
      vim.ui.select = function()
        asked = true
      end
      local cursor_action = require("grammar_vim.cursor_action")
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
      local errors = {}

      cursor_action.apply(bufnr, 0, 3, function(err)
        table.insert(errors, err or "none")
      end)
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "none" }, { "I have a cat." }, false }, { errors, lines, asked })
    end)

    it("asks which of the overlapping suggestions to apply, in column order, without advice-only ones", function()
      local asked = {}
      vim.ui.select = function(items, opts, on_choice)
        table.insert(asked, {
          prompt = opts.prompt,
          labels = vim.tbl_map(opts.format_item, items),
        })
        on_choice(items[2])
      end
      local cursor_action = require("grammar_vim.cursor_action")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "He make a big mistake." })
      render.show(bufnr, {
        {
          id = "1",
          category = "engagement",
          range = { start_row = 0, start_col = 3, end_row = 0, end_col = 16 },
          original = "make a big mi",
          fix = "none",
          message = "Advice.",
        },
        {
          id = "2",
          category = "clarity",
          range = { start_row = 0, start_col = 3, end_row = 0, end_col = 14 },
          original = "make a big ",
          fix = "replace",
          replacement = "makes a ",
          message = "Shorter.",
        },
        {
          id = "3",
          category = "correctness",
          range = { start_row = 0, start_col = 3, end_row = 0, end_col = 7 },
          original = "make",
          fix = "replace",
          replacement = "makes",
          message = "Agreement.",
        },
      })
      local errors = {}

      cursor_action.apply(bufnr, 0, 4, function(err)
        table.insert(errors, err or "none")
      end)
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          {
            prompt = "Apply which suggestion?",
            labels = { "Correctness: makes — Agreement.", "Clarity: makes a  — Shorter." },
          },
        },
        { "none" },
        { "He makes a mistake." },
      }, { asked, errors, lines })
    end)

    it("does nothing when the choice is cancelled", function()
      vim.ui.select = function(_items, _opts, on_choice)
        on_choice(nil)
      end
      local cursor_action = require("grammar_vim.cursor_action")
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
        {
          id = "2",
          category = "clarity",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 7 },
          original = "has a",
          fix = "replace",
          replacement = "owns a",
          message = "Clearer.",
        },
      })
      local errors = {}

      cursor_action.apply(bufnr, 0, 3, function(err)
        table.insert(errors, err or "none")
      end)
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        remaining = #render.suggestions(bufnr),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "none" }, { lines = { "I has a cat." }, remaining = 2 } }, { errors, after })
    end)

    it("refuses a choice whose text changed while the selector was open", function()
      local pending_choice
      vim.ui.select = function(items, _opts, on_choice)
        pending_choice = function()
          on_choice(items[1])
        end
      end
      local cursor_action = require("grammar_vim.cursor_action")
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
        {
          id = "2",
          category = "clarity",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 7 },
          original = "has a",
          fix = "replace",
          replacement = "owns a",
          message = "Clearer.",
        },
      })
      local errors = {}

      cursor_action.apply(bufnr, 0, 3, function(err)
        table.insert(errors, err or "none")
      end)
      vim.api.nvim_buf_set_text(bufnr, 0, 3, 0, 4, { "i" })
      pending_choice()
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { "the text changed since the check; the outdated suggestion was removed" },
        { "I his a cat." },
      }, { errors, lines })
    end)

    it("explains why nothing was applied", function()
      local cursor_action = require("grammar_vim.cursor_action")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat. It is so." })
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
          category = "clarity",
          range = { start_row = 0, start_col = 13, end_row = 0, end_col = 22 },
          original = "It is so.",
          fix = "none",
          message = "Vague.",
        },
      })
      vim.api.nvim_buf_set_text(bufnr, 0, 3, 0, 4, { "i" })
      local errors = {}
      local function collect(err, level)
        table.insert(errors, { err, level })
      end

      cursor_action.apply(bufnr, 0, 3, collect)
      cursor_action.apply(bufnr, 0, 15, collect)
      cursor_action.apply(bufnr, 0, 0, collect)
      local remaining = #render.suggestions(bufnr)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          { "the text changed since the check; the outdated suggestion was removed", "warn" },
          { "this suggestion has no direct fix; dismiss it instead", "warn" },
          { "no suggestion under the cursor", "info" },
        },
        1,
      }, { errors, remaining })
    end)
  end)

  describe("dismiss()", function()
    it("asks which overlapping suggestion to dismiss, advice-only ones included, and keeps the text", function()
      local asked = {}
      vim.ui.select = function(items, opts, on_choice)
        table.insert(asked, { prompt = opts.prompt, labels = vim.tbl_map(opts.format_item, items) })
        on_choice(items[2])
      end
      local cursor_action = require("grammar_vim.cursor_action")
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
        {
          id = "2",
          category = "clarity",
          range = { start_row = 0, start_col = 2, end_row = 0, end_col = 7 },
          original = "has a",
          fix = "none",
          message = "Vague.",
        },
      })
      local errors = {}

      cursor_action.dismiss(bufnr, 0, 3, function(err)
        table.insert(errors, err or "none")
      end)
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        remaining = vim.tbl_map(function(suggestion)
          return suggestion.original
        end, render.suggestions(bufnr)),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        {
          { prompt = "Dismiss which suggestion?", labels = { "Correctness: have — Agreement.", "Clarity: Vague." } },
        },
        { "none" },
        { lines = { "I has a cat." }, remaining = { "has" } },
      }, { asked, errors, after })
    end)
  end)
end)
