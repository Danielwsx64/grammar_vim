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

  describe("remember()", function()
    it("keeps suggestions per buffer and extmark", function()
      local state = require("grammar_vim.state")
      local suggestion = { id = "1" }

      state.remember(1, 7, suggestion)

      assert.same({ suggestion, nil, nil, { 7 }, {} }, {
        state.suggestion_for(1, 7),
        state.suggestion_for(1, 8),
        state.suggestion_for(2, 7),
        state.extmark_ids(1),
        state.extmark_ids(2),
      })
    end)
  end)

  describe("forget_extmark()", function()
    it("drops one suggestion", function()
      local state = require("grammar_vim.state")
      state.remember(1, 7, { id = "1" })
      state.remember(1, 9, { id = "2" })

      state.forget_extmark(1, 7)
      state.forget_extmark(3, 7)

      assert.same({ 9 }, state.extmark_ids(1))
    end)
  end)

  describe("forget()", function()
    it("drops the buffer's suggestions, hint and token and stops its job", function()
      local state = require("grammar_vim.state")
      local signals = {}
      local token = state.begin(1)
      state.track(1, token, {
        kill = function(_self, signal)
          table.insert(signals, signal)
        end,
      })
      state.remember(1, 7, { id = "1" })
      state.set_hint_id(1, 12)

      state.forget(1)

      assert.same(
        { {}, nil, false, { 15 } },
        { state.extmark_ids(1), state.hint_id(1), state.is_current(1, token), signals }
      )
    end)
  end)
end)
