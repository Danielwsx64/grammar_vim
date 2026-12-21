describe("grammar_vim.category", function()
  describe("names()", function()
    it("lists every category from the highest priority", function()
      local category = require("grammar_vim.category")

      assert.same({ "correctness", "clarity", "engagement", "delivery", "false_friend", "fluency" }, category.names())
    end)

    it("returns a copy the caller can change", function()
      local category = require("grammar_vim.category")

      table.remove(category.names())

      assert.are.equal(6, #category.names())
    end)
  end)

  describe("normalize()", function()
    it("orders categories by priority", function()
      local category = require("grammar_vim.category")

      assert.same(
        { "clarity", "delivery", "false_friend" },
        category.normalize({ "false_friend", "delivery", "clarity" })
      )
    end)

    it("drops duplicates and unknown names", function()
      local category = require("grammar_vim.category")

      assert.same({ "correctness" }, category.normalize({ "correctness", "spelling", "correctness" }))
    end)
  end)

  describe("is_valid()", function()
    it("accepts known categories and rejects anything else", function()
      local category = require("grammar_vim.category")

      assert.same({ true, true, false, false, false }, {
        category.is_valid("correctness"),
        category.is_valid("false_friend"),
        category.is_valid("spelling"),
        category.is_valid(nil),
        category.is_valid(1),
      })
    end)
  end)

  describe("priority()", function()
    it("ranks categories in list order", function()
      local category = require("grammar_vim.category")

      assert.same({ 1, 2, 3, 4, 5, 6 }, vim.tbl_map(category.priority, category.names()))
    end)
  end)

  describe("highlight_group()", function()
    it("names one span group per category", function()
      local category = require("grammar_vim.category")

      assert.same({
        "GrammarVimCorrectness",
        "GrammarVimClarity",
        "GrammarVimEngagement",
        "GrammarVimDelivery",
        "GrammarVimFalseFriend",
        "GrammarVimFluency",
      }, vim.tbl_map(category.highlight_group, category.names()))
    end)
  end)

  describe("sign_highlight_group()", function()
    it("names one sign group per category", function()
      local category = require("grammar_vim.category")

      assert.same({
        "GrammarVimSignCorrectness",
        "GrammarVimSignClarity",
        "GrammarVimSignEngagement",
        "GrammarVimSignDelivery",
        "GrammarVimSignFalseFriend",
        "GrammarVimSignFluency",
      }, vim.tbl_map(category.sign_highlight_group, category.names()))
    end)
  end)

  describe("virtual_text_highlight_group()", function()
    it("names one virtual-text group per category", function()
      local category = require("grammar_vim.category")

      assert.same({
        "GrammarVimVirtualTextCorrectness",
        "GrammarVimVirtualTextClarity",
        "GrammarVimVirtualTextEngagement",
        "GrammarVimVirtualTextDelivery",
        "GrammarVimVirtualTextFalseFriend",
        "GrammarVimVirtualTextFluency",
      }, vim.tbl_map(category.virtual_text_highlight_group, category.names()))
    end)
  end)

  describe("label()", function()
    it("names each category for display", function()
      local category = require("grammar_vim.category")

      assert.same(
        { "Correctness", "Clarity", "Engagement", "Delivery", "False friend", "Fluency" },
        vim.tbl_map(category.label, category.names())
      )
    end)
  end)
end)
