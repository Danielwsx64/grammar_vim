if vim.g.loaded_grammar_vim == 1 then
  return
end

if vim.fn.has("nvim-0.11") == 0 then
  vim.api.nvim_echo({ { "grammar_vim requires Neovim >= 0.11", "ErrorMsg" } }, true, {})
  return
end

vim.g.loaded_grammar_vim = 1
