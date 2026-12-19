LUA_DIRS := lua plugin spec
LUAROCKS := luarocks --lua-version=5.1
MASON_BIN := $(HOME)/.local/share/nvim/mason/bin
export PATH := $(PATH):$(MASON_BIN)
LUA_LS ?= lua-language-server
SPEC ?=

.PHONY: deps fmt fmt-check lint typecheck test docs check

deps:
	$(LUAROCKS) --local install busted
	$(LUAROCKS) --local install nlua

fmt:
	stylua $(LUA_DIRS)

fmt-check:
	stylua --check $(LUA_DIRS)

lint:
	selene $(LUA_DIRS)

typecheck:
	@export VIMRUNTIME=$$(nvim --clean --headless -c 'lua io.write(vim.env.VIMRUNTIME)' -c q); \
	for dir in lua plugin; do \
		$(LUA_LS) --check $$dir --configpath $(CURDIR)/.luarc.json --checklevel=Warning || exit 1; \
	done

test:
	eval $$($(LUAROCKS) path --local) && busted $(SPEC)

docs:
	panvimdoc --project-name grammar_vim --input-file README.md --vim-version "Neovim >= 0.11" --toc true --demojify true --treesitter true

check: fmt-check lint typecheck test
