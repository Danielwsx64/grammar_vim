describe("grammar_vim.filetype_filter", function()
  describe("is_allowed()", function()
    it("allows everything with an empty filter and only listed filetypes otherwise", function()
      local filetype_filter = require("grammar_vim.filetype_filter")

      assert.same({ true, true, true, false, false }, {
        filetype_filter.is_allowed("lua", {}),
        filetype_filter.is_allowed("", {}),
        filetype_filter.is_allowed("markdown", { "markdown", "text" }),
        filetype_filter.is_allowed("lua", { "markdown", "text" }),
        filetype_filter.is_allowed("", { "markdown" }),
      })
    end)
  end)

  describe("refusal()", function()
    it("explains why a buffer may not be checked", function()
      local filetype_filter = require("grammar_vim.filetype_filter")

      assert.same(
        { nil, "filetype gitcommit is not in filetypes", "buffers without a filetype are not in filetypes" },
        {
          filetype_filter.refusal("markdown", { "markdown" }),
          filetype_filter.refusal("gitcommit", { "markdown" }),
          filetype_filter.refusal("", { "markdown" }),
        }
      )
    end)
  end)
end)
