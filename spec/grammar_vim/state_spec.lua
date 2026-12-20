describe("grammar_vim.state", function()
  before_each(function()
    package.loaded["grammar_vim.state"] = nil
  end)

  describe("begin()", function()
    it("makes the previous token stale and stops its job", function()
      local state = require("grammar_vim.state")
      local signals = {}
      local job = {
        kill = function(_self, signal)
          table.insert(signals, signal)
        end,
      }

      local first = state.begin(1)
      state.track(1, first, job)
      local second = state.begin(1)
      state.begin(1)

      assert.same({ false, false, { 15 } }, { state.is_current(1, first), state.is_current(1, second), signals })
    end)

    it("keeps buffers independent", function()
      local state = require("grammar_vim.state")

      local token_one = state.begin(1)
      local token_two = state.begin(2)

      assert.same({ true, true }, { state.is_current(1, token_one), state.is_current(2, token_two) })
    end)
  end)

  describe("track()", function()
    it("ignores a job from a stale check", function()
      local state = require("grammar_vim.state")
      local killed = false
      local stale = state.begin(1)
      state.begin(1)

      state.track(1, stale, {
        kill = function()
          killed = true
        end,
      })
      state.begin(1)

      assert.are.equal(false, killed)
    end)
  end)
end)
