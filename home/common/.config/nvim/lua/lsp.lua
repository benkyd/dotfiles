-- Language servers. Neovim starts them itself once they're enabled at the
-- bottom of this file: nvim-lspconfig supplies the server definitions and
-- blink.cmp the completion. Rust is set up by rustaceanvim in plugins.lua.
--
-- Keys (my old ones, lspsaga behind the peeks): gd peek definition, gt peek
-- type definition, gr finder, gDD definition (gDv / gDx in a split right /
-- below, as Rex's C-b v / C-b x), gT type definition, gR
-- references, gi implementation, gn/gN next/previous diagnostic, K hover,
-- gI/gO incoming/outgoing calls, gf format, gw strip whitespace, <A-CR> code
-- action, <leader>gr rename. Neovim's own grn/gra/grr/gri/grt, ]d/[d and
-- <C-s> signature help (insert mode) still work.

vim.api.nvim_create_autocmd('LspAttach', {
    callback = function(ev)
        local function map(lhs, rhs, desc)
            vim.keymap.set('n', lhs, rhs, { buffer = ev.buf, desc = desc })
        end
        map('gd', '<Cmd>Lspsaga peek_definition<CR>', 'Peek definition')
        map('gt', '<Cmd>Lspsaga peek_type_definition<CR>', 'Peek type definition')
        map('gr', '<Cmd>Lspsaga finder<CR>', 'References and implementations')
        map('gDD', vim.lsp.buf.definition, 'Go to definition')
        map('gDv', function() vim.cmd.vsplit(); vim.lsp.buf.definition() end, 'Definition in split right')
        map('gDx', function() vim.cmd.split(); vim.lsp.buf.definition() end, 'Definition in split below')
        map('gT', vim.lsp.buf.type_definition, 'Go to type definition')
        map('gR', vim.lsp.buf.references, 'References')
        map('gi', vim.lsp.buf.implementation, 'Go to implementation')
        map('gn', function() vim.diagnostic.jump({ count = 1, float = true }) end, 'Next diagnostic')
        map('gN', function() vim.diagnostic.jump({ count = -1, float = true }) end, 'Previous diagnostic')
        map('K', '<Cmd>Lspsaga hover_doc<CR>', 'Hover')
        map('gI', '<Cmd>Lspsaga incoming_calls<CR>', 'Incoming calls')
        map('gO', '<Cmd>Lspsaga outgoing_calls<CR>', 'Outgoing calls')
        map('gf', function() require('conform').format({ bufnr = ev.buf, lsp_format = 'fallback' }) end, 'Format')
        map('gw', '<Cmd>StripWhitespace<CR>', 'Strip trailing whitespace')
        map('<A-CR>', vim.lsp.buf.code_action, 'Code action')
        map('<leader>gr', vim.lsp.buf.rename, 'Rename')

        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client and client.name == 'clangd' then
            map('<leader>gg', '<Cmd>LspClangdSwitchSourceHeader<CR>', 'Switch header/source')
        end
    end,
})

-- C/C++: the clangd wrapper in ~/bin if there is one, else clangd from PATH
local clangd = vim.fn.expand('~/bin/clangd')
vim.lsp.config('clangd', {
    cmd = {
        vim.fn.executable(clangd) == 1 and clangd or 'clangd',
        '--background-index',
        '--limit-results=100',
        '-j=4',
    },
})

-- clangd crashes now and then, so restart it automatically.
-- :ClangdStop turns clangd off until :ClangdStart.
do
    local stopped, crashes, last_crash = false, 0, 0

    vim.api.nvim_create_autocmd('LspDetach', {
        callback = function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            if stopped or not client or client.name ~= 'clangd' then return end

            -- Let every buffer detach, then check clangd has really gone
            vim.defer_fn(function()
                if stopped or #vim.lsp.get_clients({ name = 'clangd' }) > 0 then return end
                local now = vim.uv.now()
                if now - last_crash > 5 * 60 * 1000 then crashes = 0 end -- stable for 5 minutes
                crashes, last_crash = crashes + 1, now
                vim.notify(('clangd crashed, restarting (crash #%d, :ClangdStop to give up)'):format(crashes),
                    vim.log.levels.WARN)
                vim.lsp.enable('clangd') -- re-attaches every open C/C++ buffer
            end, 500)
        end,
    })

    vim.api.nvim_create_user_command('ClangdStop', function()
        stopped = true
        vim.lsp.enable('clangd', false)
        vim.notify('clangd stopped. :ClangdStart turns it back on.')
    end, {})

    vim.api.nvim_create_user_command('ClangdStart', function()
        stopped, crashes = false, 0
        vim.lsp.enable('clangd')
        vim.notify('clangd started.')
    end, {})
end

vim.lsp.config('lua_ls', {
    settings = {
        Lua = {
            runtime = { version = 'LuaJIT' },
            diagnostics = { globals = { 'vim' } },
            workspace = { library = { vim.env.VIMRUNTIME }, checkThirdParty = false },
        },
    },
})

-- Zig: build-on-save is off as it is slow. Syntax and basic semantic errors
-- still come from zls itself; run `zig build check` for full compiler errors.
vim.lsp.config('zls', {
    settings = {
        zls = {
            enable_build_on_save = false,
            warn_style = true,
            enable_argument_placeholders = true, -- completing fn( inserts the parameters
            completion_label_details = true,
            semantic_tokens = 'full',
            highlight_global_var_declarations = true,
            inlay_hints_show_parameter_name = true,
            inlay_hints_show_variable_type_hints = false,
            inlay_hints_show_builtin = false,
        },
    },
})

vim.lsp.enable({
    'clangd',
    'zls', -- must match the installed zig version
    'lua_ls',
    'pyright',
    'bashls',
    'cmake',
    'jsonls',
    'ts_ls',
    'cssls',
    'html',
})

vim.lsp.inlay_hint.enable(true) -- parameter names and types inline

vim.diagnostic.config({
    float = { source = true, border = 'rounded' }, -- <C-w>d shows the full message
    virtual_text = true,
    virtual_lines = false,
    signs = {
        text = {
            [vim.diagnostic.severity.ERROR] = '\u{f057}',
            [vim.diagnostic.severity.WARN] = '\u{f071}',
            [vim.diagnostic.severity.HINT] = '\u{f0eb}',
            [vim.diagnostic.severity.INFO] = '\u{f05a}',
        },
    },
})

-- Switch between end-of-line diagnostics and full lines underneath
vim.keymap.set('n', '<leader>x', function()
    local config = vim.diagnostic.config()
    vim.diagnostic.config({
        virtual_text = not config.virtual_text,
        virtual_lines = not config.virtual_lines,
    })
end, { desc = 'Toggle line diagnostics' })
