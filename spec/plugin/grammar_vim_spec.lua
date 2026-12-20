describe("plugin/grammar_vim.lua", function()
  it("defines the command and mappings without loading the plugin modules", function()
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
      range = ".",
      mapping = "<Cmd>Grammar check<CR>",
      visual_mapping = ":Grammar check<CR>",
      cancel_mapping = "<Cmd>Grammar cancel<CR>",
      clear_mapping = "<Cmd>Grammar clear<CR>",
      preview_mapping = "<Cmd>Grammar preview<CR>",
      apply_mapping = "<Cmd>Grammar apply<CR>",
      dismiss_mapping = "<Cmd>Grammar dismiss<CR>",
      loaded = {},
    }, {
      command = vim.api.nvim_get_commands({})["Grammar"] ~= nil,
      range = vim.api.nvim_get_commands({})["Grammar"].range,
      mapping = vim.fn.maparg("<Plug>(GrammarVimCheck)", "n"),
      visual_mapping = vim.fn.maparg("<Plug>(GrammarVimCheck)", "x"),
      cancel_mapping = vim.fn.maparg("<Plug>(GrammarVimCancel)", "n"),
      clear_mapping = vim.fn.maparg("<Plug>(GrammarVimClear)", "n"),
      preview_mapping = vim.fn.maparg("<Plug>(GrammarVimPreview)", "n"),
      apply_mapping = vim.fn.maparg("<Plug>(GrammarVimApply)", "n"),
      dismiss_mapping = vim.fn.maparg("<Plug>(GrammarVimDismiss)", "n"),
      loaded = loaded,
    })
  end)
end)
