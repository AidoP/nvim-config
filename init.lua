-- Disable unused built-in features
vim.g.loaded_node_provider = 0;
vim.g.loaded_perl_provider = 0;
vim.g.loaded_python3_provider = 0;
vim.g.loaded_ruby_provider = 0;
-- Replaced by neo-tree; must be set before netrw loads
vim.g.loaded_netrw = 1;
vim.g.loaded_netrwPlugin = 1;

-- Binding
vim.g.mapleader = " ";
vim.g.maplocalleader = " ";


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
vim.o.wildmode = 'noselect:lastused,full';
vim.o.wildoptions = 'pum';
require('vim._core.ui2').enable();


vim.keymap.set("c", "<Up>", function()
  return vim.fn.wildmenumode() == 1 and "<C-E><Up>" or "<Up>"
end, { expr = true })
vim.keymap.set("c", "<Down>", function()
  return vim.fn.wildmenumode() == 1 and "<C-E><Down>" or "<Down>"
end, { expr = true })

-- Terminal Pane
-- Each toggle keeps one terminal per working directory (i.e. per project).
-- Show/hide is decided by the current buffer, and each window remembers what it showed
-- before any toggle terminal (shared between toggles, so switching from one terminal to
-- another replaces it and hiding returns to the original buffer).
-- Switches use keepalt so the terminal never becomes the alternate buffer (Ctrl-6).
local function terminal_toggle(name, cmd)
    local termbufs = {};

    local function running(buf)
        if buf == nil or not vim.api.nvim_buf_is_valid(buf) then
            return false;
        end
        return vim.fn.jobwait({ vim.bo[buf].channel }, 0)[1] == -1;
    end

    return function()
        local current = vim.api.nvim_get_current_buf();
        -- Hide when in any of this toggle's terminals, even one for another directory
        if vim.b[current].term_toggle == name then
            local prev = vim.w.term_prev;
            if not (prev and vim.api.nvim_buf_is_loaded(prev)) then
                -- Previous buffer is gone: use the most recently used listed buffer instead
                local bufs = vim.fn.getbufinfo({ buflisted = 1 });
                table.sort(bufs, function(a, b) return a.lastused > b.lastused end);
                prev = bufs[1] and bufs[1].bufnr;
            end
            if prev then
                vim.cmd.buffer({ prev, mods = { keepalt = true } });
            else
                vim.cmd.enew({ mods = { keepalt = true } });
            end
            return;
        end

        local cwd = vim.fn.getcwd();
        local buf = termbufs[cwd];
        if not vim.b[current].term_toggle then
            vim.w.term_prev = current;
        end
        if not running(buf) then
            -- Replace a missing or exited terminal with a fresh process
            if buf ~= nil and vim.api.nvim_buf_is_valid(buf) then
                vim.api.nvim_buf_delete(buf, { force = true });
            end
            buf = vim.api.nvim_create_buf(false, false);
            termbufs[cwd] = buf;
            vim.b[buf].term_toggle = name;
            vim.b[buf].term_cwd = cwd;
            vim.cmd.buffer({ buf, mods = { keepalt = true } });
            vim.fn.jobstart(cmd(), { term = true, cwd = cwd });
        else
            vim.cmd.buffer({ buf, mods = { keepalt = true } });
        end
        vim.cmd.startinsert();
    end
end
-- Record exit codes for the statusline
vim.api.nvim_create_autocmd('TermClose', {
    callback = function(ev)
        vim.b[ev.buf].term_exit = vim.v.event.status;
        vim.cmd.redrawstatus({ bang = true });
    end,
});
vim.keymap.set(
    {"n", "t"},
    "<A-Space>",
    terminal_toggle("shell", function() return { vim.o.shell } end),
    {desc = "Toggle Terminal"}
)
vim.keymap.set(
    {"n", "t"},
    "<A-c>",
    terminal_toggle("claude", function() return { "claude" } end),
    {desc = "Toggle Claude Code"}
)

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

-- Project Picker
local projects_dir = '/main/projects'
-- Projects ordered by most recently accessed file, then the rest alphabetically
local function project_list()
    -- Current directory, buffers from this session (most recent first), then files from previous sessions
    local bufs = vim.fn.getbufinfo()
    table.sort(bufs, function(a, b) return a.lastused > b.lastused end)
    local files = { vim.fn.getcwd() }
    for _, buf in ipairs(bufs) do
        table.insert(files, buf.name)
    end
    vim.list_extend(files, vim.v.oldfiles)

    local all, seen = {}, {}
    local prefix = '^' .. vim.pesc(projects_dir) .. '/([^/]+)'
    for _, file in ipairs(files) do
        local name = file:match(prefix)
        if name and not seen[name] and vim.fn.isdirectory(vim.fs.joinpath(projects_dir, name)) == 1 then
            seen[name] = true
            table.insert(all, name)
        end
    end

    local rest = {}
    for name, type in vim.fs.dir(projects_dir) do
        if type == 'directory' and not seen[name] then
            table.insert(rest, name)
        end
    end
    table.sort(rest)
    return vim.list_extend(all, rest)
end

-- First README* file in a project, if any
local function find_readme(dir)
    local found
    for name, type in vim.fs.dir(dir) do
        if type == 'file' and name:lower():match('^readme') and (found == nil or name < found) then
            found = name
        end
    end
    return found and vim.fs.joinpath(dir, found)
end

local function pick_project()
    local actions = require('telescope.actions')
    local action_state = require('telescope.actions.state')
    local conf = require('telescope.config').values
    local finders = require('telescope.finders')
    local pickers = require('telescope.pickers')
    local previewers = require('telescope.previewers')

    local function open(name)
        local dir = vim.fs.joinpath(projects_dir, name)
        vim.cmd.cd(dir)
        require('neo-tree.command').execute({ action = 'show', dir = dir })
    end

    local readme_previewer = previewers.new_buffer_previewer({
        dyn_title = function(_, entry)
            local readme = find_readme(entry.path)
            return readme and vim.fs.basename(readme) or 'README'
        end,
        define_preview = function(self, entry)
            local readme = find_readme(entry.path)
            if readme then
                conf.buffer_previewer_maker(readme, self.state.bufnr, { bufname = self.state.bufname })
            else
                vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, { '(no README)' })
            end
        end,
    })

    pickers.new({
        prompt_title = 'Projects',
        results_title = false,
        sorting_strategy = 'ascending',
        layout_config = { prompt_position = 'top' },
        dynamic_preview_title = true,
    }, {
        finder = finders.new_table({
            results = project_list(),
            entry_maker = function(name)
                return { value = name, display = name, ordinal = name, path = vim.fs.joinpath(projects_dir, name) }
            end,
        }),
        sorter = conf.generic_sorter({}),
        previewer = readme_previewer,
        attach_mappings = function(prompt_bufnr)
            actions.select_default:replace(function()
                local entry = action_state.get_selected_entry()
                local query = action_state.get_current_line()
                actions.close(prompt_bufnr)
                if entry then
                    open(entry.value)
                elseif query == '' then
                    return
                elseif query:find('/') or query:sub(1, 1) == '.' then
                    vim.notify('Invalid project name: ' .. query, vim.log.levels.ERROR)
                else
                    -- No match: create a project named after the query
                    vim.fn.mkdir(vim.fs.joinpath(projects_dir, query), 'p')
                    open(query)
                end
            end)
            return true
        end,
    }):find()
end
vim.keymap.set("n", "<Leader>fp", pick_project, {desc = "Find Project"})

-- Open the picker when started without files from $HOME (e.g. remote sessions)
vim.api.nvim_create_autocmd(
    'VimEnter',
    {
        callback = function()
            if vim.fn.argc() == 0 and vim.fn.getcwd() == vim.env.HOME then
                vim.schedule(pick_project)
            end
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
    "https://github.com/MunifTanjim/nui.nvim",
    { src = "https://github.com/nvim-neo-tree/neo-tree.nvim", version = vim.version.range("3") },
--     "https://github.com/nvim-tree/nvim-web-devicons",
});
local plugin = {
    telescope = require("telescope"),
    gitsigns = require("gitsigns"),
    which_key = require("which-key"),
    neo_tree = require("neo-tree"),
};

-- File Tree
plugin.neo_tree.setup({
    -- Name buffers relative to the CWD (like `:edit`) rather than by absolute path
    open_files_using_relative_paths = true,
    window = {
        position = "right",
    },
    filesystem = {
        follow_current_file = { enabled = true },
        hijack_netrw_behavior = "open_current",
    },
    -- No devicons/Nerd Font: plain arrows for folders, letters for git status
    default_component_configs = {
        icon = { folder_closed = "▸", folder_open = "▾", folder_empty = "▹", default = " " },
        git_status = {
            symbols = {
                added = "A", modified = "M", deleted = "D", renamed = "R",
                untracked = "?", ignored = "!", unstaged = "", staged = "S", conflict = "C",
            },
        },
    },
});
vim.keymap.set("n", "<Leader>ft", "<cmd>Neotree toggle<CR>", {desc = "File Tree"})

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
Statusline = {};
-- Split windows always get a statusline; blend it into the tree's background instead
local blank_statusline = { ["neo-tree"] = "%#NeoTreeNormal#" }
-- Toggle terminals: which terminal, its project, and whether it's still running
function Statusline.terminal(bufid, active)
    local function escape(s) return (s:gsub("%%", "%%%%")) end
    local cwd = vim.b[bufid].term_cwd or ""
    local exit = vim.b[bufid].term_exit
    local status = exit == nil and "running" or ("exited " .. exit)
    local label = " " .. vim.b[bufid].term_toggle .. " · " .. escape(vim.fn.fnamemodify(cwd, ":t")) .. " "
    if not active then
        return label .. "%=" .. status .. " "
    end
    local mode = vim.api.nvim_get_mode().mode == "t" and " TERMINAL" or " NORMAL"
    return mode..
        label..
        "%="..
        escape(vim.fn.fnamemodify(cwd, ":~"))..
        " %#Normal# "..status.." %#StatusLine# "
end
vim.api.nvim_create_autocmd('ModeChanged', {
    pattern = { '*:t', 't:*' },
    callback = function() vim.cmd.redrawstatus() end,
})
function Statusline.active()
    local bufid = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
    local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufid })
    if blank_statusline[filetype] then
        return blank_statusline[filetype]
    elseif vim.b[bufid].term_toggle then
        return Statusline.terminal(bufid, true)
    end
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
    if blank_statusline[filetype] then
        return blank_statusline[filetype]
    elseif vim.b[bufid].term_toggle then
        return Statusline.terminal(bufid, false)
    end
    local modified = vim.api.nvim_get_option_value("modified", { buf = bufid })
    local state = " "
    if modified then
        state = "+"
    end

    return " "..state.." %f%="..filetype.." ";
end
-- Set once globally so every window (including ones never entered, like a tree opened with
-- "show") uses it. "%!" runs in the real current window, so compare it with the window being drawn.
function Statusline.render()
    if vim.g.statusline_winid == vim.api.nvim_get_current_win() then
        return Statusline.active()
    end
    return Statusline.inactive()
end
vim.o.statusline = "%!v:lua.Statusline.render()";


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
    -- Per-project settings. rust-analyzer ignores workspace settings (`cargo.*`, `check.*`) in a
    -- project rust-analyzer.toml when loading the workspace, so they must come from the client.
    -- Forward the project's rust-analyzer.toml as client settings (Neovim has no TOML parser).
    before_init = function(_, config)
        local ra = config.settings['rust-analyzer']
        local ratoml = config.root_dir and vim.fs.joinpath(config.root_dir, 'rust-analyzer.toml')
        if ratoml and vim.uv.fs_stat(ratoml) then
            local parse = 'import json, sys, tomllib; json.dump(tomllib.load(open(sys.argv[1], "rb")), sys.stdout)'
            local result = vim.system({ 'python3', '-c', parse, ratoml }, { text = true }):wait()
            if result.code == 0 then
                config.settings['rust-analyzer'] = vim.tbl_deep_extend('force', ra, vim.json.decode(result.stdout))
                ra = config.settings['rust-analyzer']
            else
                vim.notify('rust-analyzer.toml: ' .. result.stderr, vim.log.levels.WARN)
            end
        end
        if config.root_dir == '/main/projects/wasmtime' then
            ra.cargo = vim.tbl_deep_extend('force', ra.cargo or {}, {
                features = { 'cranelift-codegen/s370' },
            })
        end
    end,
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
