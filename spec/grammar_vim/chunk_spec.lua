describe("grammar_vim.chunk", function()
  describe("split()", function()
    it("keeps short text in one chunk", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({ { first_row = 0, lines = { "One.", "", "Two." } } }, chunk.split({ "One.", "", "Two." }, 0, 100))
    end)

    it("splits between paragraphs, keeping blank lines with the paragraph before", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 0, lines = { "First one.", "" } },
        { first_row = 2, lines = { "Second one." } },
      }, chunk.split({ "First one.", "", "Second one." }, 0, 14))
    end)

    it("packs paragraphs together up to the size", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 0, lines = { "Aaa.", "", "Bbb.", "" } },
        { first_row = 4, lines = { "Ccc." } },
      }, chunk.split({ "Aaa.", "", "Bbb.", "", "Ccc." }, 0, 12))
    end)

    it("splits an oversized paragraph between lines", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 0, lines = { "Line one.", "Line two." } },
        { first_row = 2, lines = { "Line three." } },
      }, chunk.split({ "Line one.", "Line two.", "Line three." }, 0, 25))
    end)

    it("keeps a line longer than the size whole", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 0, lines = { "Short." } },
        { first_row = 1, lines = { "A rather long line of text." } },
        { first_row = 2, lines = { "End." } },
      }, chunk.split({ "Short.", "A rather long line of text.", "End." }, 0, 10))
    end)

    it("leaves out chunks without text", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 2, lines = { "Text." } },
      }, chunk.split({ "     ", "     ", "Text." }, 0, 6))
    end)

    it("offsets rows by the first row", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({
        { first_row = 10, lines = { "Aaa.", "" } },
        { first_row = 12, lines = { "Bbb." } },
      }, chunk.split({ "Aaa.", "", "Bbb." }, 10, 7))
    end)

    it("counts characters, not bytes", function()
      local chunk = require("grammar_vim.chunk")

      assert.same(
        { { first_row = 0, lines = { "Olá ação.", "", "Fim." } } },
        chunk.split({ "Olá ação.", "", "Fim." }, 0, 16)
      )
    end)

    it("returns nothing for no lines", function()
      local chunk = require("grammar_vim.chunk")

      assert.same({}, chunk.split({}, 0, 100))
    end)
  end)
end)
