describe("grammar_vim.fix", function()
  before_each(function()
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end
  end)

  describe("apply()", function()
    it("replaces only the flagged fragment and removes its mark", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a cat.", "Next line." })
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
      local extmark_id = render.marks_at(bufnr, 0, 2)[1].extmark_id

      local result = { fix.apply(bufnr, extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true }, { lines = { "I have a cat.", "Next line." }, marks = {} } }, { result, after })
    end)

    it("is reverted by one undo", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, false)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "I has a very big cat." })
      vim.bo[bufnr].undolevels = vim.bo[bufnr].undolevels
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

      fix.apply(bufnr, render.marks_at(bufnr, 0, 2)[1].extmark_id)
      local applied = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_call(bufnr, function()
        vim.cmd("silent undo")
      end)
      local undone = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "I have a very big cat." }, { "I has a very big cat." } }, { applied, undone })
    end)

    it("deletes a fragment with the space before it", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "It is really redundant." })
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 6, end_row = 0, end_col = 12 },
          original = "really",
          fix = "delete",
          message = "Redundant.",
        },
      })

      local result = { fix.apply(bufnr, render.marks_at(bufnr, 0, 6)[1].extmark_id) }
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true }, { "It is redundant." } }, { result, lines })
    end)

    it("deletes a fragment at the start of a line with the space after it", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Basically, this works." })
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 10 },
          original = "Basically,",
          fix = "delete",
          message = "Filler.",
        },
      })

      fix.apply(bufnr, render.marks_at(bufnr, 0, 0)[1].extmark_id)
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ "this works." }, lines)
    end)

    it("removes the line when the deleted fragment is the whole line, even indented", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Keep this.", "  Said twice.", "Keep that." })
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 1, start_col = 2, end_row = 1, end_col = 13 },
          original = "Said twice.",
          fix = "delete",
          message = "Redundant line.",
        },
        {
          id = "2",
          category = "correctness",
          range = { start_row = 1, start_col = 2, end_row = 1, end_col = 6 },
          original = "Said",
          fix = "replace",
          replacement = "Told",
          message = "Overlapping.",
        },
      })
      local extmark_id = vim.tbl_filter(function(mark)
        return mark.suggestion.fix == "delete"
      end, render.marks_at(bufnr, 1, 2))[1].extmark_id

      local result = { fix.apply(bufnr, extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true }, { lines = { "Keep this.", "Keep that." }, marks = {} } }, { result, after })
    end)

    it("keeps the other marks on the line aligned after a longer replacement", function()
      local fix = require("grammar_vim.fix")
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
          fix = "replace",
          replacement = "huge",
          message = "Vague.",
        },
      })

      fix.apply(bufnr, render.marks_at(bufnr, 0, 2)[1].extmark_id)
      local remaining = vim.tbl_map(function(suggestion)
        return { suggestion.original, suggestion.range }
      end, render.suggestions(bufnr))
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "very big", { start_row = 0, start_col = 9, end_row = 0, end_col = 17 } } }, remaining)
    end)

    it("refuses a suggestion whose text changed, removes its mark and keeps the text", function()
      local fix = require("grammar_vim.fix")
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
      local extmark_id = render.marks_at(bufnr, 0, 2)[1].extmark_id
      vim.api.nvim_buf_set_text(bufnr, 0, 3, 0, 4, { "i" })

      local result = { fix.apply(bufnr, extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { nil, "the text changed since the check; the outdated suggestion was removed" },
        { lines = { "I his a cat." }, marks = {} },
      }, { result, after })
    end)

    it("refuses a suggestion without a direct fix and keeps its mark", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "It is so." })
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 0, start_col = 0, end_row = 0, end_col = 9 },
          original = "It is so.",
          fix = "none",
          message = "Vague.",
        },
      })
      local extmark_id = render.marks_at(bufnr, 0, 0)[1].extmark_id

      local result = { fix.apply(bufnr, extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        kept = render.mark_by_id(bufnr, extmark_id) ~= nil,
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({
        { nil, "this suggestion has no direct fix; dismiss it instead" },
        { lines = { "It is so." }, kept = true },
      }, { result, after })
    end)

    it("undoes a whole-line deletion in one step", function()
      local fix = require("grammar_vim.fix")
      local render = require("grammar_vim.render")
      local bufnr = vim.api.nvim_create_buf(false, false)
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Keep this.", "Said twice." })
      vim.bo[bufnr].undolevels = vim.bo[bufnr].undolevels
      render.show(bufnr, {
        {
          id = "1",
          category = "clarity",
          range = { start_row = 1, start_col = 0, end_row = 1, end_col = 11 },
          original = "Said twice.",
          fix = "delete",
          message = "Redundant line.",
        },
      })

      fix.apply(bufnr, render.marks_at(bufnr, 1, 0)[1].extmark_id)
      local applied = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_call(bufnr, function()
        vim.cmd("silent undo")
      end)
      local undone = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { "Keep this." }, { "Keep this.", "Said twice." } }, { applied, undone })
    end)

    it("refuses to edit a buffer that is not modifiable and keeps the mark", function()
      local fix = require("grammar_vim.fix")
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
      local extmark_id = render.marks_at(bufnr, 0, 2)[1].extmark_id
      vim.bo[bufnr].modifiable = false

      local result = { fix.apply(bufnr, extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        kept = render.mark_by_id(bufnr, extmark_id) ~= nil,
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same(
        { { nil, "the buffer is not modifiable" }, { lines = { "I has a cat." }, kept = true } },
        { result, after }
      )
    end)

    it("reports a missing buffer or suggestion", function()
      local fix = require("grammar_vim.fix")
      local bufnr = vim.api.nvim_create_buf(false, true)

      local unknown = { fix.apply(bufnr, 9999) }
      vim.api.nvim_buf_delete(bufnr, { force = true })
      local gone = { fix.apply(bufnr, 1) }

      assert.same({ { nil, "the suggestion is gone" }, { nil, "the buffer is gone" } }, { unknown, gone })
    end)
  end)

  describe("dismiss()", function()
    it("removes the mark and its sign without touching the text", function()
      local fix = require("grammar_vim.fix")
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

      local result = { fix.dismiss(bufnr, render.marks_at(bufnr, 0, 2)[1].extmark_id) }
      local after = {
        lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false),
        marks = vim.api.nvim_buf_get_extmarks(bufnr, render.NAMESPACE, 0, -1, {}),
      }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ { true }, { lines = { "I has a cat." }, marks = {} } }, { result, after })
    end)

    it("reports a missing suggestion", function()
      local fix = require("grammar_vim.fix")
      local bufnr = vim.api.nvim_create_buf(false, true)

      local result = { fix.dismiss(bufnr, 9999) }
      vim.api.nvim_buf_delete(bufnr, { force = true })

      assert.same({ nil, "the suggestion is gone" }, result)
    end)
  end)
end)
