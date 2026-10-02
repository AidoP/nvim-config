-- Disable unused built-in features
vim.g.loaded_node_provider = 0;
vim.g.loaded_perl_provider = 0;
vim.g.loaded_python3_provider = 0;
vim.g.loaded_ruby_provider = 0;

-- Binding
vim.g.mapleader = " ";
vim.g.maplocalleader = " ";

-- Netrw
vim.g.netrw_liststyle = 1
vim.g.netrw_liststyle = 1
vim.keymap.set("n", "<Leader>ft", "<cmd>Explore<CR>", {desc = "File Tree"})

-- Editing
vim.o.fileencodings = 'utf8'
vim.o.swapfile = false;
vim.o.undofile = true;
vim.o.cursorline = true
vim.o.wrap = false
vim.o.foldmethod = 'indent'
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldtext = ''
vim.o.foldlevel = 8
vim.o.foldlevelstart = 8
vim.o.foldnestmax = 8

-- Indentation
vim.o.expandtab = true;
vim.o.list = true;
vim.o.listchars = 'trail:·,tab:>-'
vim.o.numberwidth = 4;
vim.o.shiftwidth = 4;
vim.o.smartindent = true;
vim.o.tabstop = 4;

-- Searching
vim.o.hlsearch = false;
vim.o.ignorecase = true;
vim.o.smartcase = true;

-- UI
vim.o.autocomplete = false;
vim.o.clipboard = 'unnamedplus';
vim.g.clipboard = 'osc52';
vim.o.colorcolumn = "122";
vim.o.textwidth = 121;
vim.o.completeopt = "menuone,noselect,popup";
vim.o.mouse = 'a';
vim.o.splitright = true;
vim.o.signcolumn = "yes";
vim.o.termguicolors = true;
vim.o.timeout = true;
vim.o.timeoutlen = 1000;
vim.wo.number = true;
vim.wo.relativenumber = true;
vim.o.wildmode = 'noselect,lastused,full';
vim.o.wildoptions = 'pum';
require('vim._core.ui2').enable();


vim.keymap.set("c", "<Up>", function()
  return vim.fn.wildmenumode() == 1 and "<C-E><Up>" or "<Up>"
end, { expr = true })
vim.keymap.set("c", "<Down>", function()
  return vim.fn.wildmenumode() == 1 and "<C-E><Down>" or "<Down>"
end, { expr = true })

-- Terminal Pane
Termbuf = nil;
Resumebuf = nil;
vim.keymap.set(
    {"n", "t"},
    "<A-Space>",
    function()
        if Resumebuf ~= nil then
            local buf = Resumebuf;
            Resumebuf = nil;
            if vim.api.nvim_buf_is_valid(buf) then
                vim.api.nvim_win_set_buf(0, buf);
                return;
            end
        else
            Resumebuf = vim.api.nvim_get_current_buf();
        end
        if Termbuf == nil or not vim.api.nvim_buf_is_valid(Termbuf) then
            Termbuf = vim.api.nvim_create_buf(false, false);
            vim.api.nvim_win_set_buf(0, Termbuf);
            vim.fn.jobstart({vim.o.shell}, { term = true });
        else
            vim.api.nvim_win_set_buf(0, Termbuf);
        end
        vim.cmd.startinsert();
    end,
    {desc = "Toggle Terminal"}
)
vim.api.nvim_create_autocmd(
    'BufLeave',
    {
        callback = function(ev)
            if ev.buf ~= Resumebuf then
                Resumebuf = nil;
            end
        end
    }
);

-- Fuzzy File Find
vim.o.findfunc = 'v:lua.Find'
local find_cache = nil
Find = function(cmdarg, cmdcomplete)
    if find_cache == nil then
        find_cache = vim.fn.systemlist('rg --files --hidden --color=never --glob="!.git"')
    end
    if #cmdarg == 0 then
        return find_cache
    else
        return vim.fn.matchfuzzy(find_cache, cmdarg)
    end
end
vim.api.nvim_create_autocmd(
    'CmdlineLeave',
    {
        callback = function()
            find_cache = nil
        end
    }
);

-- Command Autocomplete
vim.api.nvim_create_autocmd(
    'CmdlineChanged',
    {
        callback = function()
            vim.fn.wildtrigger()
        end
    }
);

-- Buffer Switching
vim.keymap.set({"n", "t"}, "<A-left>", function() vim.cmd("wincmd h") end, {desc = "Window Left"});
vim.keymap.set({"n", "t"}, "<A-right>", function() vim.cmd("wincmd l") end, {desc = "Window Right"});
vim.keymap.set({"n", "t"}, "<A-up>", function() vim.cmd("wincmd k") end, {desc = "Window Up"});
vim.keymap.set({"n", "t"}, "<A-down>", function() vim.cmd("wincmd j") end, {desc = "Window Down"});
vim.keymap.set(
    'n',
    "<C-Tab>",
    ':b ',
    { desc = "Select Buffer" }
);
vim.keymap.set(
    't',
    "<C-Tab>",
    '<C-\\><C-n>:b ',
    { desc = "Select Buffer" }
);
vim.keymap.set(
    {'n', 't'},
    "<C-x>",
    function() vim.api.nvim_buf_delete(0, {}) end,
    { desc = "Close Buffer" }
)

-- Diagnostics
vim.diagnostic.config({
    severity_sort = true,
    signs = true,
    underline = true,
    virtual_lines = true,
    virtual_text = false,
});


-- Packages
vim.pack.add({
    "https://github.com/nvim-lua/plenary.nvim",
    "https://github.com/nvim-telescope/telescope.nvim",
    "https://github.com/folke/which-key.nvim",
    "https://github.com/lewis6991/gitsigns.nvim",
--     "https://github.com/nvim-tree/nvim-web-devicons",
});
local plugin = {
    telescope = require("telescope"),
    gitsigns = require("gitsigns"),
    which_key = require("which-key"),
};

local builtin = require('telescope.builtin')
vim.keymap.set('n', '<leader>ff', builtin.find_files, { desc = 'Telescope find files' })
vim.keymap.set('n', '<leader>fg', builtin.live_grep, { desc = 'Telescope live grep' })
vim.keymap.set('n', '<leader>fb', builtin.buffers, { desc = 'Telescope buffers' })
vim.keymap.set('n', '<leader>fh', builtin.help_tags, { desc = 'Telescope help tags' })

plugin.which_key.setup({});

-- Git Integration
plugin.gitsigns.setup({
    -- See `:help gitsigns.txt`
    diff_opts = {
        vertical = true,
    },
    signs = {
        add = { text = '+' },
        change = { text = '~' },
        delete = { text = '_' },
        topdelete = { text = '‾' },
        changedelete = { text = '~' },
    },
    on_attach = function(bufnr)
        local function map(mode, l, r, opts)
            opts = opts or {}
            opts.buffer = bufnr
            vim.keymap.set(mode, l, r, opts)
        end
        map('n', ']c', function()
            if vim.wo.diff then
                vim.cmd.normal({']c', bang = true})
            else
                plugin.gitsigns.nav_hunk('next')
            end
        end, {desc="Next Change"})


        map('n', '[c', function()
            if vim.wo.diff then
                vim.cmd.normal({'[c', bang = true})
            else
                plugin.gitsigns.nav_hunk('prev')
            end
        end, {desc="Previous Change"})
    end,
});
vim.keymap.set("n", "<Leader>gb", function() plugin.gitsigns.blame() end, {desc = "Git Blame"})
vim.keymap.set("n", "<Leader>gp", function() plugin.gitsigns.preview_hunk_inline() end, {desc = "Preview Git Hunk"})
vim.keymap.set("n", "<Leader>gs", function() plugin.gitsigns.stage_hunk() end, {desc = "Git Stage Hunk"})
vim.keymap.set("n", "<Leader>ggs", function() plugin.gitsigns.stage_buffer() end, {desc = "Git Stage Buffer"})


-- Status Line
vim.api.nvim_create_autocmd('User', {
    pattern = 'LspProgressUpdate',
    callback = function() vim.cmd.redrawstatus() end,
})
Statusline = {
    group = vim.api.nvim_create_augroup("statusline", { clear = true }),
};
function Statusline.active()
    local bufid = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
    local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufid })
    local modified = vim.api.nvim_get_option_value("modified", { buf = bufid })
    local state = " "
    if modified then
        state = "+"
    end

    return " "..
        state..
        " %f "..
        vim.diagnostic.status()..
        "%="..
        filetype..
        " %#Normal# %p%% %o %#StatusLine# %l:%c "
end
function Statusline.inactive()
    local bufid = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
    local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufid })
    local modified = vim.api.nvim_get_option_value("modified", { buf = bufid })
    local state = " "
    if modified then
        state = "+"
    end

    return " "..state.." %f%="..filetype.." ";
end
vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, {
    group = Statusline.group,
    desc = "Activate statusline on focus",
    callback = function()
        vim.opt_local.statusline = "%!v:lua.Statusline.active()";
    end,
})
vim.api.nvim_create_autocmd({ "WinLeave", "BufLeave" }, {
    group = Statusline.group,
    desc = "Deactivate statusline on focus",
    callback = function()
        vim.opt_local.statusline = "%!v:lua.Statusline.inactive()";
    end,
})


-- LSP
vim.lsp.inlay_hint.enable(true)
vim.lsp.codelens.enable()

vim.keymap.set('i', '<C-space>', vim.lsp.completion.get, {desc = "Autocomplete"})
vim.api.nvim_create_autocmd('LspAttach', {
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client then
            if client:supports_method('textDocument/completion') then
                vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
            end
            if client:supports_method('textDocument/linkedEditingRange') then
                vim.lsp.linked_editing_range.enable(true, { client_id = client.id })
            end
        end
    end
});

vim.lsp.config['lua'] = {
    cmd = { 'lua-language-server' },
    filetypes = { 'lua' },
    root_markers = { '.git' },
    settings = {
        Lua = {
            telemetry = { enable = false },
        },
    },
    on_init = function(client)
        local join = vim.fs.joinpath
        if client.workspace_folders then
            local path = client.workspace_folders[1].name

            -- Don't do anything if there is project local config
            if vim.uv.fs_stat(join(path, '.luarc.json')) or vim.uv.fs_stat(join(path, '.luarc.jsonc')) then
                return
            end
        end

        local nvim_settings = {
            runtime = {
                -- Tell the language server which version of Lua you're using
                version = 'LuaJIT',
            },
            diagnostics = {
                -- Get the language server to recognize the `vim` global
                globals = {'vim'}
            },
            workspace = {
                checkThirdParty = false,
                library = {
                    -- Make the server aware of Neovim runtime files
                    vim.env.VIMRUNTIME,
                    vim.fn.stdpath('config'),
                },
            },
        }

        client.config.settings.Lua = vim.tbl_deep_extend(
            'force',
            nvim_settings,
            client.config.settings.Lua
        )
    end,
};

vim.lsp.config['rust'] = {
    -- cmd = { '/main/projects/rust-analyzer/target/debug/rust-analyzer', '-v', '-v', '-v' },
    cmd = { 'rust-analyzer' },
    filetypes = { 'rust' },
    root_markers = { 'Cargo.lock', '.git' },
    settings = {
        ['rust-analyzer'] = {
        },
    },
};

vim.lsp.config['clangd'] = {
    cmd = { 'clangd' },
    filetypes = { 'c', 'cpp' },
    root_markers = { '.clangd', '.git' },
    settings = {},
};

vim.lsp.config['python'] = {
    cmd = { 'pylsp', '-vvvv' },
    filetypes = { 'python' },
    root_markers = {
        'pyproject.toml',
        'setup.py',
        'setup.cfg',
        'requirements.txt',
        'Pipfile',
        '.git',
    },
};

vim.lsp.config['ruff'] = {
    cmd = { 'ruff', 'server' },
    filetypes = { 'python' },
    root_markers = { 'pyproject.toml', 'ruff.toml', '.ruff.toml', '.git' },
    settings = {},
};

vim.lsp.enable({'lua', 'rust', 'clangd', 'python', 'ruff'})
