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

      local first = state.begin(1, "anthropic", 1)
      state.track(1, first, job)
      local second = state.begin(1, "anthropic", 1)
      state.begin(1, "anthropic", 1)

      assert.same({ false, false, { 15 } }, { state.is_current(1, first), state.is_current(1, second), signals })
    end)

    it("keeps buffers independent", function()
      local state = require("grammar_vim.state")

      local token_one = state.begin(1, "anthropic", 1)
      local token_two = state.begin(2, "anthropic", 1)

      assert.same({ true, true }, { state.is_current(1, token_one), state.is_current(2, token_two) })
    end)
  end)

  describe("progress()", function()
    it("records the provider and the number of chunks of the running check", function()
      local state = require("grammar_vim.state")

      state.begin(1, "gemini", 3)

      assert.same({ { provider_name = "gemini", done = 0, total = 3 }, nil }, { state.progress(1), state.progress(2) })
    end)

    it("returns a copy", function()
      local state = require("grammar_vim.state")
      state.begin(1, "gemini", 3)

      state.progress(1).done = 2

      assert.same({ provider_name = "gemini", done = 0, total = 3 }, state.progress(1))
    end)
  end)

  describe("advance()", function()
    it("counts one more shown chunk of the current check only", function()
      local state = require("grammar_vim.state")
      local stale = state.begin(1, "anthropic", 3)
      local current = state.begin(1, "anthropic", 3)

      state.advance(1, current)
      state.advance(1, stale)

      assert.same({ provider_name = "anthropic", done = 1, total = 3 }, state.progress(1))
    end)
  end)

  describe("finish()", function()
    it("ends the current check and keeps its token current", function()
      local state = require("grammar_vim.state")
      local token = state.begin(1, "anthropic", 1)

      state.finish(1, token)

      assert.same({ nil, true }, { state.progress(1), state.is_current(1, token) })
    end)

    it("ignores a stale token", function()
      local state = require("grammar_vim.state")
      local stale = state.begin(1, "anthropic", 1)
      state.begin(1, "gemini", 2)

      state.finish(1, stale)

      assert.same({ provider_name = "gemini", done = 0, total = 2 }, state.progress(1))
    end)
  end)

  describe("cancel()", function()
    it("stops the running job and makes its token stale", function()
      local state = require("grammar_vim.state")
      local signals = {}
      local token = state.begin(1, "anthropic", 1)
      state.track(1, token, {
        kill = function(_self, signal)
          table.insert(signals, signal)
        end,
      })

      local cancelled = state.cancel(1)

      assert.same({ true, { 15 }, false, nil }, { cancelled, signals, state.is_current(1, token), state.progress(1) })
    end)

    it("does nothing when no check is running", function()
      local state = require("grammar_vim.state")
      local token = state.begin(1, "anthropic", 1)
      state.finish(1, token)

      assert.same({ false, false, true }, { state.cancel(1), state.cancel(2), state.is_current(1, token) })
    end)
  end)

  describe("track()", function()
    it("ignores a job from a stale check", function()
      local state = require("grammar_vim.state")
      local killed = false
      local stale = state.begin(1, "anthropic", 1)
      state.begin(1, "anthropic", 1)

      state.track(1, stale, {
        kill = function()
          killed = true
        end,
      })
      state.begin(1, "anthropic", 1)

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
    it("never hands out a token of a check started before the buffer was unloaded", function()
      local state = require("grammar_vim.state")
      local before_unload = state.begin(1, "anthropic", 1)

      state.forget(1)
      local after_unload = state.begin(1, "anthropic", 1)

      assert.same({ false, true }, { state.is_current(1, before_unload), state.is_current(1, after_unload) })
    end)

    it("drops the buffer's suggestions, hint, token and progress and stops its job", function()
      local state = require("grammar_vim.state")
      local signals = {}
      local token = state.begin(1, "anthropic", 1)
      state.track(1, token, {
        kill = function(_self, signal)
          table.insert(signals, signal)
        end,
      })
      state.remember(1, 7, { id = "1" })
      state.set_hint_id(1, 12)

      state.forget(1)

      assert.same(
        { {}, nil, false, nil, { 15 } },
        { state.extmark_ids(1), state.hint_id(1), state.is_current(1, token), state.progress(1), signals }
      )
    end)
  end)
end)
