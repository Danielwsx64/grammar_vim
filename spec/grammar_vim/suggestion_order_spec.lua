describe("grammar_vim.suggestion_order", function()
  describe("sort()", function()
    it("orders by row, then start column, then end column without changing its input", function()
      local suggestion_order = require("grammar_vim.suggestion_order")
      local suggestions = {
        { id = "1", range = { start_row = 1, start_col = 0, end_row = 1, end_col = 3 } },
        { id = "2", range = { start_row = 0, start_col = 4, end_row = 0, end_col = 9 } },
        { id = "3", range = { start_row = 0, start_col = 4, end_row = 0, end_col = 6 } },
        { id = "4", range = { start_row = 0, start_col = 1, end_row = 0, end_col = 2 } },
      }

      local ordered = suggestion_order.sort(suggestions)

      assert.same({ { "4", "3", "2", "1" }, { "1", "2", "3", "4" } }, {
        vim.tbl_map(function(suggestion)
          return suggestion.id
        end, ordered),
        vim.tbl_map(function(suggestion)
          return suggestion.id
        end, suggestions),
      })
    end)
  end)
end)
