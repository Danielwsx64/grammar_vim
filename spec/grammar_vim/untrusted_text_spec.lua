describe("grammar_vim.untrusted_text", function()
  describe("plain()", function()
    it("replaces control characters with spaces", function()
      local untrusted_text = require("grammar_vim.untrusted_text")

      assert.are.equal("one two three four", untrusted_text.plain("one\ntwo\tthree\27four"))
    end)

    it("keeps ordinary and non-ASCII text unchanged", function()
      local untrusted_text = require("grammar_vim.untrusted_text")

      assert.are.equal("Café — naïve.", untrusted_text.plain("Café — naïve."))
    end)
  end)
end)
