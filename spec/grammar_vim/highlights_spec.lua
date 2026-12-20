describe("grammar_vim.highlights", function()
  after_each(function()
    for _, name in ipairs({ "Correctness", "Clarity", "Engagement", "Delivery", "FalseFriend" }) do
      vim.api.nvim_set_hl(0, "GrammarVim" .. name, {})
      vim.api.nvim_set_hl(0, "GrammarVimSign" .. name, {})
      vim.api.nvim_set_hl(0, "GrammarVimVirtualText" .. name, {})
    end
  end)

  describe("define()", function()
    it("links every group to a standard group", function()
      local highlights = require("grammar_vim.highlights")

      highlights.define()

      assert.same({
        GrammarVimCorrectness = "SpellBad",
        GrammarVimClarity = "SpellLocal",
        GrammarVimEngagement = "SpellLocal",
        GrammarVimDelivery = "SpellLocal",
        GrammarVimFalseFriend = "SpellCap",
        GrammarVimSignCorrectness = "ErrorMsg",
        GrammarVimSignClarity = "Directory",
        GrammarVimSignEngagement = "Directory",
        GrammarVimSignDelivery = "Directory",
        GrammarVimSignFalseFriend = "WarningMsg",
        GrammarVimVirtualTextCorrectness = "ErrorMsg",
        GrammarVimVirtualTextClarity = "Directory",
        GrammarVimVirtualTextEngagement = "Directory",
        GrammarVimVirtualTextDelivery = "Directory",
        GrammarVimVirtualTextFalseFriend = "WarningMsg",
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
        GrammarVimVirtualTextCorrectness = vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextCorrectness" }).link,
        GrammarVimVirtualTextClarity = vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextClarity" }).link,
        GrammarVimVirtualTextEngagement = vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextEngagement" }).link,
        GrammarVimVirtualTextDelivery = vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextDelivery" }).link,
        GrammarVimVirtualTextFalseFriend = vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextFalseFriend" }).link,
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

      assert.same({ "SpellBad", "Directory" }, {
        vim.api.nvim_get_hl(0, { name = "GrammarVimCorrectness" }).link,
        vim.api.nvim_get_hl(0, { name = "GrammarVimVirtualTextClarity" }).link,
      })
    end)
  end)
end)
