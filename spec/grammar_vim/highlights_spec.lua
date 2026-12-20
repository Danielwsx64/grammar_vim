describe("grammar_vim.highlights", function()
  after_each(function()
    for _, name in ipairs({ "Correctness", "Clarity", "Engagement", "Delivery", "FalseFriend" }) do
      vim.api.nvim_set_hl(0, "GrammarVim" .. name, {})
      vim.api.nvim_set_hl(0, "GrammarVimSign" .. name, {})
    end
  end)

  describe("define()", function()
    it("links every group to a standard group", function()
      local highlights = require("grammar_vim.highlights")

      highlights.define()

      assert.same({
        GrammarVimCorrectness = "DiagnosticUnderlineError",
        GrammarVimClarity = "DiagnosticUnderlineWarn",
        GrammarVimEngagement = "DiagnosticUnderlineInfo",
        GrammarVimDelivery = "DiagnosticUnderlineHint",
        GrammarVimFalseFriend = "SpellRare",
        GrammarVimSignCorrectness = "DiagnosticSignError",
        GrammarVimSignClarity = "DiagnosticSignWarn",
        GrammarVimSignEngagement = "DiagnosticSignInfo",
        GrammarVimSignDelivery = "DiagnosticSignHint",
        GrammarVimSignFalseFriend = "Special",
      }, {
        GrammarVimCorrectness = vim.api.nvim_get_hl(0, { name = "GrammarVimCorrectness" }).link,
        GrammarVimClarity = vim.api.nvim_get_hl(0, { name = "GrammarVimClarity" }).link,
        GrammarVimEngagement = vim.api.nvim_get_hl(0, { name = "GrammarVimEngagement" }).link,
        GrammarVimDelivery = vim.api.nvim_get_hl(0, { name = "GrammarVimDelivery" }).link,
        GrammarVimFalseFriend = vim.api.nvim_get_hl(0, { name = "GrammarVimFalseFriend" }).link,
        GrammarVimSignCorrectness = vim.api.nvim_get_hl(0, { name = "GrammarVimSignCorrectness" }).link,
        GrammarVimSignClarity = vim.api.nvim_get_hl(0, { name = "GrammarVimSignClarity" }).link,
        GrammarVimSignEngagement = vim.api.nvim_get_hl(0, { name = "GrammarVimSignEngagement" }).link,
        GrammarVimSignDelivery = vim.api.nvim_get_hl(0, { name = "GrammarVimSignDelivery" }).link,
        GrammarVimSignFalseFriend = vim.api.nvim_get_hl(0, { name = "GrammarVimSignFalseFriend" }).link,
      })
    end)

    it("keeps a user definition", function()
      vim.api.nvim_set_hl(0, "GrammarVimClarity", { underdouble = true })
      local highlights = require("grammar_vim.highlights")

      highlights.define()

      assert.same(
        { underdouble = true, cterm = { underdouble = true } },
        vim.api.nvim_get_hl(0, { name = "GrammarVimClarity" })
      )
    end)

    it("restores the links after a colorscheme clears them", function()
      local highlights = require("grammar_vim.highlights")
      highlights.define()

      vim.cmd("highlight clear")
      vim.api.nvim_exec_autocmds("ColorScheme", {})

      assert.are.equal("DiagnosticUnderlineError", vim.api.nvim_get_hl(0, { name = "GrammarVimCorrectness" }).link)
    end)
  end)
end)
