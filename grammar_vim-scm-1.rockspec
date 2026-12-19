rockspec_format = "3.0"
package = "grammar_vim"
version = "scm-1"

source = {
  url = "git+https://github.com/Danielwsx64/grammar_vim",
}

description = {
  summary = "A Grammarly-like writing assistant for Neovim, powered by the LLM of your choice",
  homepage = "https://github.com/Danielwsx64/grammar_vim",
  license = "MIT",
  labels = { "neovim", "plugin", "grammar", "llm" },
}

dependencies = {
  "lua >= 5.1",
}

test_dependencies = {
  "nlua",
}

build = {
  type = "builtin",
  copy_directories = {
    "doc",
    "plugin",
  },
}

test = {
  type = "busted",
}
