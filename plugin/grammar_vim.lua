if vim.g.loaded_grammar_vim == 1 then
  return
end

if vim.fn.has("nvim-0.11") == 0 then
  vim.api.nvim_echo({ { "grammar_vim requires Neovim >= 0.11", "ErrorMsg" } }, true, {})
  return
end

vim.g.loaded_grammar_vim = 1

vim.api.nvim_create_user_command("Grammar", function(opts)
  require("grammar_vim.command").run(opts)
end, {
  nargs = "+",
  range = true,
  desc = "grammar_vim: check the buffer and work with its suggestions",
  complete = function(arg_lead, cmdline)
    return require("grammar_vim.command").complete(arg_lead, cmdline)
  end,
})

vim.keymap.set("n", "<Plug>(GrammarVimCheck)", "<Cmd>Grammar check<CR>", { desc = "Grammar: check the buffer" })
-- ":" in visual mode inserts the '<,'> range of the selection; <Cmd> would not see the selection's marks yet.
vim.keymap.set("x", "<Plug>(GrammarVimCheck)", ":Grammar check<CR>", {
  silent = true,
  desc = "Grammar: check the selected lines",
})
vim.keymap.set("n", "<Plug>(GrammarVimCancel)", "<Cmd>Grammar cancel<CR>", { desc = "Grammar: cancel the check" })
vim.keymap.set("n", "<Plug>(GrammarVimClear)", "<Cmd>Grammar clear<CR>", { desc = "Grammar: remove all suggestions" })
vim.keymap.set("n", "<Plug>(GrammarVimNext)", "<Cmd>Grammar next<CR>", { desc = "Grammar: next suggestion" })
vim.keymap.set("n", "<Plug>(GrammarVimPrev)", "<Cmd>Grammar prev<CR>", { desc = "Grammar: previous suggestion" })
vim.keymap.set("n", "<Plug>(GrammarVimPreview)", "<Cmd>Grammar preview<CR>", {
  desc = "Grammar: preview the suggestion under the cursor",
})
vim.keymap.set("n", "<Plug>(GrammarVimApply)", "<Cmd>Grammar apply<CR>", {
  desc = "Grammar: apply the suggestion under the cursor",
})
vim.keymap.set("n", "<Plug>(GrammarVimDismiss)", "<Cmd>Grammar dismiss<CR>", {
  desc = "Grammar: dismiss the suggestion under the cursor",
})
