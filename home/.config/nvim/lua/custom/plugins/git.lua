-- Git, VS Code style. Under <leader>g:
--   gd  the main screen, like VS Code's Source Control (Diffview): all changes side by side; on the left the branch,
--       the changed files and under them the commit graph of all branches (Enter on a commit: its changes).
--       In the file list: - stage / unstage a file, c commit, P push, p pull, b branches, t to the graph, q close
--   gg  Source Control screen (Neogit): staged / unstaged / untracked files, s stage, u unstage, x discard,
--       c commit, P push, p pull, b branches, l log, Tab shows a file's diff inline, ? all keys
--   gh  history of this file (Diffview)      gl  the commit graph full screen (Enter: a commit side by side)
--   gc  commit menu: c commits the staged changes (the message opens in a buffer: :wq commits, q cancels),
--       a amends the last commit, w rewords it
--   gb  switch branch (list with preview)
-- Changes in the margin, stage/reset single hunks, blame: gitsigns (<leader>h..., ]c / [c), see init.lua.
local close_diffview = { 'n', 'q', '<cmd>DiffviewClose<cr>', { desc = 'Close Diffview' } }

local function neogit_menu(name)
  return function() require('neogit').open { name } end
end

-- The commit graph of all branches (gitgraph.nvim): one colour per branch, drawn with kitty's own branch symbols
-- (smooth lanes, like VS Code's graph). Each commit takes two rows: the dot with its hash and branch names, then the
-- message. Enter on a commit shows its changes side by side (Diffview), V + Enter a range of commits; q goes back.
local graph_args = { all = true, max_count = 500 }
local graph_fields = {
  side = { 'hash', 'branch_name', 'tag' }, -- under Diffview's file list: narrow
  full = { 'hash', 'timestamp', 'author', 'branch_name', 'tag' },
}

-- :setlocal for a window (vim.wo[win].x = y acts like :set and also changes the window's default for buffers shown in
-- it later, and for windows opened from it)
local function setlocal(win, name, value) vim.api.nvim_set_option_value(name, value, { scope = 'local', win = win }) end

local function draw_graph(win, layout)
  local gitgraph = require 'gitgraph'
  gitgraph.config.format.fields = graph_fields[layout]
  -- a redraw keeps the cursor where it was (gitgraph puts it on the current commit, which is right the first time)
  local cursor = vim.w[win].git_graph and vim.api.nvim_win_get_cursor(win)
  local ok, err = pcall(vim.api.nvim_win_call, win, function() gitgraph.draw({}, graph_args) end)
  if not ok then vim.notify('Commit graph: ' .. tostring(err), vim.log.levels.WARN) end
  if cursor then pcall(vim.api.nvim_win_set_cursor, win, { math.min(cursor[1], vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))), 0 }) end
  setlocal(win, 'number', false)
  setlocal(win, 'relativenumber', false)
  setlocal(win, 'signcolumn', 'no')
  setlocal(win, 'cursorline', true)
  vim.w[win].git_graph = layout
end

local function graph_win(tab)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab or 0)) do
    if vim.w[win].git_graph then return win end
  end
end

-- <leader>gl: the graph full screen, in a tab of its own
local function graph()
  vim.cmd 'tabnew'
  local empty = vim.api.nvim_get_current_buf()
  draw_graph(vim.api.nvim_get_current_win(), 'full')
  if vim.api.nvim_buf_is_valid(empty) and empty ~= vim.api.nvim_get_current_buf() then vim.api.nvim_buf_delete(empty, {}) end
end

-- In Diffview's changes screen: the graph under the file list, as VS Code's Source Control shows Changes over Graph
local function open_side_graph(view)
  local panel = view.panel and view.panel.winid
  if view.rev_arg or not panel or not vim.api.nvim_win_is_valid(panel) or graph_win(view.tabpage) then return end
  if vim.bo[vim.api.nvim_win_get_buf(panel)].filetype ~= 'DiffviewFiles' then return end
  local height = math.floor(vim.api.nvim_win_get_height(panel) * 0.55)
  vim.api.nvim_win_call(panel, function()
    vim.cmd('belowright ' .. height .. 'split')
    local win = vim.api.nvim_get_current_win()
    draw_graph(win, 'side')
    setlocal(win, 'winbar', '%#Title# Graph') -- after drawing: window options follow the buffer shown
    setlocal(win, 'winfixheight', true)
  end)
end

-- Redraw the graph of the current tab (after a commit, push, pull, branch switch, or coming back to the tab)
local function refresh_graph()
  local win = graph_win()
  if win then draw_graph(win, vim.w[win].git_graph) end
end

-- q in the graph: close Diffview when the graph is part of it, else close the graph's tab
local function close_graph()
  if require('diffview.lib').get_current_view() then return vim.cmd 'DiffviewClose' end
  if #vim.api.nvim_list_tabpages() > 1 then return vim.cmd 'tabclose' end
  vim.cmd 'enew'
end

-- Above Diffview's file list: the current branch and, when it has a remote, its sync state as in VS Code's status bar
-- (↑ commits to push, ↓ commits to pull). Read with git when Diffview opens or comes back into view, and after Neogit
-- commits, pushes, pulls, fetches or switches branches.
vim.g.git_branch_label = ''

local function update_branch_label()
  local cwd = vim.fn.getcwd()
  vim.system({ 'git', 'branch', '--show-current' }, { cwd = cwd, text = true }, function(head)
    if head.code ~= 0 then return end
    local branch = vim.trim(head.stdout)
    if branch == '' then branch = 'detached HEAD' end
    vim.system({ 'git', 'rev-list', '--left-right', '--count', '@{upstream}...HEAD' }, { cwd = cwd, text = true }, function(sync)
      local behind, ahead = (sync.stdout or ''):match '(%d+)%s+(%d+)'
      local label = ' \u{e0a0} ' .. branch
      if sync.code == 0 and ahead then label = label .. ('   ↑%s ↓%s'):format(ahead, behind) end
      vim.schedule(function()
        vim.g.git_branch_label = label
        vim.cmd 'redrawstatus!'
      end)
    end)
  end)
end

local function show_branch_on_panels()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
    if ft == 'DiffviewFiles' or ft == 'DiffviewFileHistory' then setlocal(win, 'winbar', '%#Title#%{g:git_branch_label}') end
  end
end

local function on_view(view)
  update_branch_label()
  show_branch_on_panels()
  if graph_win() then refresh_graph() else open_side_graph(view) end
end

-- Side-by-side diffs coloured like VS Code: the left side shows what was removed in red, the right side what was
-- added in green; a changed line gets a light tint and its changed characters a strong one. Vim's own diff colours
-- are the same on both sides (a grey-blue "changed" line), which says nothing about what went away and what came.
local function diff_colors()
  vim.api.nvim_set_hl(0, 'DiffviewRemovedLine', { bg = '#4a272f' })
  vim.api.nvim_set_hl(0, 'DiffviewRemovedText', { bg = '#7a3343' })
  vim.api.nvim_set_hl(0, 'DiffviewAddedLine', { bg = '#26402f' })
  vim.api.nvim_set_hl(0, 'DiffviewAddedText', { bg = '#36603f' })
end

local side_colors = {
  a = 'DiffAdd:DiffviewRemovedLine,DiffChange:DiffviewRemovedLine,DiffText:DiffviewRemovedText,'
    .. 'DiffTextAdd:DiffviewRemovedText,DiffDelete:DiffviewDiffDeleteDim',
  b = 'DiffAdd:DiffviewAddedLine,DiffChange:DiffviewAddedLine,DiffText:DiffviewAddedText,'
    .. 'DiffTextAdd:DiffviewAddedText,DiffDelete:DiffviewDiffDeleteDim',
}

return {
  {
    'sindrets/diffview.nvim',
    dependencies = 'nvim-lua/plenary.nvim',
    cmd = { 'DiffviewOpen', 'DiffviewFileHistory', 'DiffviewClose' },
    keys = {
      { '<leader>gd', '<cmd>DiffviewOpen<cr>', desc = '[G]it [D]iff: all changes side by side' },
      { '<leader>gh', '<cmd>DiffviewFileHistory %<cr>', desc = '[G]it [H]istory of this file' },
    },
    opts = {
      enhanced_diff_hl = true,
      view = { merge_tool = { layout = 'diff3_mixed' } },
      file_panel = { win_config = { width = 45 } }, -- the graph sits under the file list
      keymaps = {
        view = { close_diffview },
        file_panel = {
          close_diffview,
          { 'n', 'c', neogit_menu 'commit', { desc = 'Commit menu (c: commit the staged changes)' } },
          { 'n', 'P', neogit_menu 'push', { desc = 'Push menu' } },
          { 'n', 'p', neogit_menu 'pull', { desc = 'Pull menu' } },
          { 'n', 'b', neogit_menu 'branch', { desc = 'Branch menu (b: switch, c: create)' } },
          {
            'n',
            't',
            function()
              local win = graph_win()
              if win then vim.api.nvim_set_current_win(win) else graph() end
            end,
            { desc = 'To the commit graph (under the file list)' },
          },
        },
        file_history_panel = { close_diffview },
      },
      hooks = {
        view_opened = on_view,
        view_enter = on_view,
        -- Two-way diffs (changes, file history): red left, green right; ╱ fills the gaps opposite added/removed
        -- lines. The merge tool (three panes) keeps the plain colours.
        diff_buf_win_enter = function(_, winid, ctx)
          if not ctx.layout_name:match '^diff2' or not side_colors[ctx.symbol] then return end
          setlocal(winid, 'winhighlight', side_colors[ctx.symbol])
          vim.opt_local.fillchars:append { diff = '╱' }
        end,
        -- No warnings on the old versions (only the real file on the right keeps them): "x is not accessed" on a
        -- version you can't edit is just noise.
        diff_buf_read = function(bufnr)
          if vim.api.nvim_buf_get_name(bufnr):match '^diffview://' then vim.diagnostic.enable(false, { bufnr = bufnr }) end
        end,
      },
    },
    config = function(_, opts)
      diff_colors()
      vim.api.nvim_create_autocmd('ColorScheme', { callback = diff_colors })
      vim.api.nvim_create_autocmd('FileType', {
        pattern = { 'DiffviewFiles', 'DiffviewFileHistory' }, -- the file list reopened with <leader>b
        callback = function() vim.schedule(show_branch_on_panels) end,
      })
      vim.api.nvim_create_autocmd('User', {
        pattern = {
          'NeogitCommitComplete', 'NeogitPushComplete', 'NeogitPullComplete', 'NeogitFetchComplete',
          'NeogitBranchCheckout', 'NeogitBranchCreate', 'NeogitReset', 'NeogitRebase', 'NeogitMerge',
        },
        callback = function()
          update_branch_label()
          refresh_graph()
        end,
      })
      require('diffview').setup(opts)
    end,
  },
  {
    'NeogitOrg/neogit',
    dependencies = { 'nvim-lua/plenary.nvim', 'sindrets/diffview.nvim', 'nvim-telescope/telescope.nvim' },
    cmd = 'Neogit',
    keys = {
      { '<leader>gg', function() require('neogit').open() end, desc = '[G]it: Source Control screen' },
      { '<leader>gc', function() require('neogit').open { 'commit' } end, desc = '[G]it [C]ommit menu (then c)' },
      { '<leader>gb', function() require('telescope.builtin').git_branches() end, desc = '[G]it [B]ranches: switch' },
    },
    opts = {
      graph_style = 'unicode',
      integrations = { diffview = true, telescope = true },
    },
    config = function(_, opts)
      require('neogit').setup(opts)
      -- In Neogit's own log (l in the Neogit screen), Enter shows the commit's changes side by side (Diffview), like
      -- in the graph, instead of Neogit's commit page. Mapped after Neogit's own keys for the buffer.
      vim.api.nvim_create_autocmd('FileType', {
        pattern = 'NeogitLogView',
        callback = function(ev)
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(ev.buf) then return end
            vim.keymap.set('n', '<cr>', function()
              local hash = vim.api.nvim_get_current_line():match '^%s*(%x%x%x%x%x%x%x+)%s'
              if hash then vim.cmd('DiffviewOpen ' .. hash .. '^!') end
            end, { buffer = ev.buf, desc = 'This commit side by side (Diffview)' })
          end)
        end,
      })
    end,
  },
  {
    -- Reviewed 2026-11-29 at this commit (unmaintained since 2025-06): it only runs `git --version`, `git status` and
    -- `git log` with fixed arguments and draws the output; no network, no files written, no dependencies. Read the
    -- code again before moving the pin.
    'isakbm/gitgraph.nvim',
    commit = 'c16daa7d7dd597caf9085644c009cfa80b75db8e',
    keys = { { '<leader>gl', graph, desc = '[G]it [L]og: commit graph of all branches' } },
    opts = function()
      -- kitty draws these private-use characters itself as branch lines (kitty 0.36+); other terminals get box lines
      local kitty = vim.env.KITTY_WINDOW_ID ~= nil or (vim.env.TERM or ''):match 'kitty' ~= nil
      local symbols = kitty
          and {
            merge_commit = '\u{f5fa}', commit = '\u{f5fb}', merge_commit_end = '\u{f5f6}', commit_end = '\u{f5f7}',
            GVER = '\u{f5d1}', GHOR = '\u{f5d0}', GCLD = '\u{f5d7}', GCRD = '╭', GCLU = '\u{f5d9}', GCRU = '\u{f5d8}',
            GLRU = '\u{f5e5}', GLRD = '\u{f5e0}', GLUD = '\u{f5de}', GRUD = '\u{f5db}', GFORKU = '\u{f5e6}',
            GFORKD = '\u{f5e6}', GRUDCD = '\u{f5db}', GRUDCU = '\u{f5da}', GLUDCD = '\u{f5de}', GLUDCU = '\u{f5dd}',
            GLRDCL = '\u{f5e0}', GLRDCR = '\u{f5e1}', GLRUCL = '\u{f5e3}', GLRUCR = '\u{f5e5}',
          }
        or { merge_commit = '◉', commit = '●', merge_commit_end = '◉', commit_end = '●' }
      return {
        symbols = symbols,
        format = { timestamp = '%d %b %Y %H:%M', fields = graph_fields.full },
        hooks = {
          on_select_commit = function(commit) vim.cmd('DiffviewOpen ' .. commit.hash .. '^!') end,
          on_select_range_commit = function(from, to) vim.cmd('DiffviewOpen ' .. from.hash .. '~1..' .. to.hash) end,
        },
      }
    end,
    config = function(_, opts)
      -- Tokyonight colours: one per branch lane, the branch names in peach (the accent colour), hash and date dim
      local function colors()
        local hl = function(name, fg, bold) vim.api.nvim_set_hl(0, name, { fg = fg, bold = bold }) end
        hl('GitGraphBranch1', '#7aa2f7')
        hl('GitGraphBranch2', '#bb9af7')
        hl('GitGraphBranch3', '#9ece6a')
        hl('GitGraphBranch4', '#e0af68')
        hl('GitGraphBranch5', '#7dcfff')
        hl('GitGraphHash', '#565f89')
        hl('GitGraphTimestamp', '#737aa2')
        hl('GitGraphAuthor', '#737aa2')
        hl('GitGraphBranchName', '#ff9e64', true)
        hl('GitGraphBranchTag', '#e0af68', true)
        hl('GitGraphBranchMsg', '#c0caf5')
      end
      colors()
      vim.api.nvim_create_autocmd('ColorScheme', { callback = colors })
      require('gitgraph').setup(opts)
      vim.api.nvim_create_autocmd('FileType', {
        pattern = 'gitgraph',
        callback = function(ev) vim.keymap.set('n', 'q', close_graph, { buffer = ev.buf, desc = 'Close the graph' }) end,
      })
    end,
  },
}
