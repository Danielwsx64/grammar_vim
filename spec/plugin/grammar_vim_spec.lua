describe("plugin/grammar_vim.lua", function()
  it("defines the command and mapping without loading the plugin modules", function()
    vim.g.loaded_grammar_vim = nil
    pcall(vim.api.nvim_del_user_command, "Grammar")
    for name in pairs(package.loaded) do
      if name:find("^grammar_vim") then
        package.loaded[name] = nil
      end
    end

    vim.cmd.source("plugin/grammar_vim.lua")
    local loaded = vim.tbl_filter(function(name)
      return name:find("^grammar_vim") ~= nil
    end, vim.tbl_keys(package.loaded))

    assert.same({
      command = true,
      mapping = "<Cmd>Grammar check<CR>",
      loaded = {},
    }, {
      command = vim.api.nvim_get_commands({})["Grammar"] ~= nil,
      mapping = vim.fn.maparg("<Plug>(GrammarVimCheck)", "n"),
      loaded = loaded,
    })
  end)
end)
