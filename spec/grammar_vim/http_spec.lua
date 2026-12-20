describe("grammar_vim.http", function()
  local original_system = vim.system
  local original_executable = vim.fn.executable

  before_each(function()
    package.loaded["grammar_vim.http"] = nil
  end)

  after_each(function()
    vim.system = original_system
    vim.fn.executable = original_executable
  end)

  describe("post()", function()
    it("keeps headers and body out of the command line in a private file", function()
      local calls = {}
      vim.system = function(command, opts, on_exit)
        local config_path = command[vim.fn.index(command, "--config") + 2]
        local stat = vim.uv.fs_stat(config_path)
        table.insert(calls, {
          command = command,
          opts = opts,
          config = table.concat(vim.fn.readfile(config_path), "\n"),
          mode = stat.mode % 512,
          config_path = config_path,
        })
        on_exit({ code = 0, signal = 0, stdout = '{"ok":true}\n__grammar_vim_status__:200', stderr = "" })
        return {}
      end
      local http = require("grammar_vim.http")
      local outcome

      http.post({
        url = "https://api.example.com/v1/messages",
        headers = { ["x-api-key"] = "sk-secret", ["content-type"] = 'application/json; q="1"' },
        body = '{"text":"private"}',
      }, { timeout = 5000 }, function(err, response)
        outcome = { err = err, response = response, fast = vim.in_fast_event() }
      end)
      vim.wait(1000, function()
        return outcome ~= nil
      end)

      local call = calls[1]
      assert.same({
        command = {
          "curl",
          "-q",
          "--silent",
          "--show-error",
          "--config",
          call.config_path,
          "--request",
          "POST",
          "--data-binary",
          "@-",
          "--write-out",
          "\n__grammar_vim_status__:%{http_code}",
          "--url",
          "https://api.example.com/v1/messages",
        },
        opts = { text = true, stdin = '{"text":"private"}', timeout = 5000 },
        config = 'header = "content-type: application/json; q=\\"1\\""\nheader = "x-api-key: sk-secret"',
        mode = 384,
        file_removed = true,
        outcome = { response = { status = 200, body = '{"ok":true}' }, fast = false },
      }, {
        command = call.command,
        opts = call.opts,
        config = call.config,
        mode = call.mode,
        file_removed = vim.uv.fs_stat(call.config_path) == nil,
        outcome = outcome,
      })
    end)

    local outcomes = {
      { label = "maps the vim.system timeout", completed = { code = 124, signal = 15 }, err = { kind = "timeout" } },
      { label = "maps a kill to cancelled", completed = { code = 0, signal = 15 }, err = { kind = "cancelled" } },
      { label = "maps the curl timeout", completed = { code = 28, signal = 0 }, err = { kind = "timeout" } },
      { label = "maps a failed connection", completed = { code = 7, signal = 0 }, err = { kind = "network" } },
      { label = "maps 401 to auth", status = 401, err = { kind = "auth", status = 401 } },
      { label = "maps 403 to auth", status = 403, err = { kind = "auth", status = 403 } },
      { label = "maps 429 to rate_limited", status = 429, err = { kind = "rate_limited", status = 429 } },
      { label = "maps 400 to bad_request", status = 400, err = { kind = "bad_request", status = 400 } },
      { label = "maps 404 to bad_request", status = 404, err = { kind = "bad_request", status = 404 } },
      { label = "maps 422 to bad_request", status = 422, err = { kind = "bad_request", status = 422 } },
      { label = "maps 503 to unavailable", status = 503, err = { kind = "unavailable", status = 503 } },
      { label = "maps 529 to unavailable", status = 529, err = { kind = "unavailable", status = 529 } },
      { label = "maps 302 to bad_response", status = 302, err = { kind = "bad_response", status = 302 } },
      {
        label = "maps a missing status to bad_response",
        completed = { code = 0, signal = 0, stdout = "garbage" },
        err = { kind = "bad_response" },
      },
    }

    for _, case in ipairs(outcomes) do
      it(case.label, function()
        local completed = case.completed
          or { code = 0, signal = 0, stdout = "secret body\n__grammar_vim_status__:" .. case.status }
        vim.system = function(_command, _opts, on_exit)
          on_exit(vim.tbl_extend("keep", completed, { stdout = "", stderr = "" }))
          return {}
        end
        local http = require("grammar_vim.http")
        local outcome

        http.post({ url = "https://example.com", headers = {}, body = "{}" }, { timeout = 1000 }, function(...)
          outcome = { ... }
        end)
        vim.wait(1000, function()
          return outcome ~= nil
        end)

        assert.same({ case.err }, outcome)
      end)
    end

    it("refuses when curl is missing", function()
      vim.fn.executable = function()
        return 0
      end
      local http = require("grammar_vim.http")

      assert.same(
        { nil, "curl not found on $PATH" },
        { http.post({ url = "https://example.com", headers = {}, body = "{}" }, { timeout = 1000 }, function() end) }
      )
    end)

    it("refuses a header with a newline", function()
      local spawned = false
      vim.system = function()
        spawned = true
        return {}
      end
      local http = require("grammar_vim.http")

      local result = {
        http.post(
          { url = "https://example.com", headers = { ["x-api-key"] = "sk\nheader = evil" }, body = "{}" },
          { timeout = 1000 },
          function() end
        ),
      }

      assert.same({ { nil, "a request header contains control characters" }, false }, { result, spawned })
    end)

    it("removes the private file when curl cannot start", function()
      local config_path
      vim.system = function(command)
        config_path = command[vim.fn.index(command, "--config") + 2]
        error("spawn failed")
      end
      local http = require("grammar_vim.http")

      local result = {
        http.post(
          { url = "https://example.com", headers = { a = "b" }, body = "{}" },
          { timeout = 1000 },
          function() end
        ),
      }

      assert.same({ { nil, "could not start curl" }, true }, { result, vim.uv.fs_stat(config_path) == nil })
    end)
  end)
end)
