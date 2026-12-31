-- Setup LSP non LSP provided files using null-ls plugin.
-- LSP diagnostics can be toggled with <space>d (see on_attach).

local docs_ft = {
	filetypes = {
		"markdown", "text"
	}
}

local null_ls = require "null-ls"
-- Linter for vim scripts.
local vim_diagnostics = null_ls.builtins.diagnostics.vint
-- LSP for documentation.
local markdownlint_diagnostics =
		null_ls.builtins.diagnostics.markdownlint.with({
		    diagnostics_format = "#{s} #{c}: #{m}",
		})
local write_good_diagnostics =
		null_ls.builtins.diagnostics.write_good.with(docs_ft)
-- LSP for web filetypes.
local tidy_diagnostics = null_ls.builtins.diagnostics.tidy
-- Miscellaneous
local todo_comments = null_ls.builtins.diagnostics.todo_comments
local trail_space = null_ls.builtins.diagnostics.trail_space

-- Formatters (null-ls)
local format_stylua = null_ls.builtins.formatting.stylua      -- lua
local format_black = null_ls.builtins.formatting.black        -- python
local format_shfmt = null_ls.builtins.formatting.shfmt        -- shell
local format_prettier = null_ls.builtins.formatting.prettier  -- js/ts/css/html (incl. babeljs)
local format_clang_format = null_ls.builtins.formatting.clang_format  -- c/cpp

-- Linters per file type (null-ls). c/cpp are covered by the clangd LSP server.
local lint_flake8 = null_ls.builtins.diagnostics.flake8       -- python
local lint_mypy = null_ls.builtins.diagnostics.mypy           -- python
local lint_pylint = null_ls.builtins.diagnostics.pylint       -- python
local lint_luacheck = null_ls.builtins.diagnostics.luacheck   -- lua
local lint_yamllint = null_ls.builtins.diagnostics.yamllint   -- yaml
local lint_taplo = null_ls.builtins.diagnostics.taplo         -- toml
local lint_checkmake = null_ls.builtins.diagnostics.checkmake -- make
local lint_cmakelang = null_ls.builtins.diagnostics.cmakelang -- cmake
local lint_gitlint = null_ls.builtins.diagnostics.gitlint     -- gitcommit
local lint_stylelint = null_ls.builtins.diagnostics.stylelint -- css/scss

local _border = "single"

null_ls.setup ({
	border = _border,
	debug = false,
	sources = {
		-- diagnostics / linters
		vim_diagnostics,
		markdownlint_diagnostics,
		write_good_diagnostics,
		tidy_diagnostics,
		todo_comments,
		trail_space,
		lint_flake8,
		lint_mypy,
		lint_pylint,
		lint_luacheck,
		lint_yamllint,
		lint_taplo,
		lint_checkmake,
		lint_cmakelang,
		lint_gitlint,
		lint_stylelint,
		-- formatters
		format_stylua,
		format_black,
		format_shfmt,
		format_prettier,
		format_clang_format,
	}
})

-- Setup LSP for programming languages
vim.keymap.set('n', '<space>e', vim.diagnostic.open_float, opts)
vim.keymap.set('n', '[d', vim.diagnostic.goto_prev, opts)
vim.keymap.set('n', ']d', vim.diagnostic.goto_next, opts)
vim.keymap.set('n', '<space>l', vim.diagnostic.setloclist, opts)
vim.keymap.set('n', '<space>q', vim.diagnostic.setqflist, opts)

local on_attach = function(client, bufnr)
	-- Enable completion triggered by <c-x><c-o>
	vim.api.nvim_buf_set_option(bufnr, 'omnifunc', 'v:lua.vim.lsp.omnifunc')

	local opts = { noremap=true, silent=true }
	local bufopts = { noremap=true, silent=true, buffer=bufnr }
	vim.keymap.set('n', '<space>gD', vim.lsp.buf.declaration, bufopts)
	vim.keymap.set('n', '<space>gd', vim.lsp.buf.definition, bufopts)
	vim.keymap.set('n', '<space>K', vim.lsp.buf.hover, bufopts)
	vim.keymap.set('n', '<space>gi', vim.lsp.buf.implementation, bufopts)
	vim.keymap.set('n', '<space>gr', vim.lsp.buf.references, bufopts)
	vim.keymap.set('n', '<space>k', vim.lsp.buf.signature_help, bufopts)
	vim.keymap.set('n', '<space>gt', vim.lsp.buf.type_definition, bufopts)
	vim.keymap.set('n', '<space>ic', vim.lsp.buf.incoming_calls, bufopts)
	vim.keymap.set('n', '<space>oc', vim.lsp.buf.outgoing_calls, bufopts)
	vim.keymap.set('n', '<space>rn', vim.lsp.buf.rename, bufopts)
	vim.keymap.set('n', '<space>ca', vim.lsp.buf.code_action, bufopts)
	vim.keymap.set('n', '<space>f', vim.lsp.buf.format, bufopts)
	-- code completion triggered by <c-space> (omnifunc is set above)
	vim.keymap.set('i', '<c-space>', '<c-x><c-o>', bufopts)
end

-- Toggle LSP diagnostics (virtual text) as they can be noisy.
local _diagnostics_visible = true
vim.keymap.set('n', '<space>d', function()
	_diagnostics_visible = not _diagnostics_visible
	vim.diagnostic.config({ virtual_text = _diagnostics_visible })
end)

-- LSP for javascript, babeljs (formatted via prettier) and typescript.
local servers = {
	"clangd",
	"vimls",
	"pyright",
	"gopls",
	"rust_analyzer",
	"tsserver", -- javascript / typescript
	"jsonls",   -- json
}

for _, lsp in pairs(servers) do
	vim.lsp.config(lsp, {
		on_attach = on_attach,
	})
	vim.lsp.enable(lsp)
end

-- Configure UI
vim.diagnostic.config{
	float = { border = _border }
}

require('lspconfig.ui.windows').default_options = {
	border = _border
}
