-- The tab bar (shown once there are 2+ tabs). Git screens open in tabs of their own and get readable names
-- ("Git: changes", "Git: graph", "Git: commit 1a2b3c4") instead of their internal buffer names
-- (diffview:///panels/0/DiffviewFilePanel). Other tabs look like Neovim's default: the number of windows when
-- there are several, the shortened path of the current file, + when something is unsaved.
local M = {}

local git_names = {
  DiffviewFileHistory = 'Git: history',
  NeogitLogView = 'Git: graph',
  gitgraph = 'Git: graph',
  NeogitStatus = 'Git: status',
  NeogitCommitMessage = 'Git: commit message',
  gitcommit = 'Git: commit message',
  NeogitCommitView = 'Git: commit',
}

local function git_label(tab)
  local wins = vim.api.nvim_tabpage_list_wins(tab)
  local fts = vim.tbl_map(function(win) return vim.bo[vim.api.nvim_win_get_buf(win)].filetype end, wins)
  if vim.tbl_contains(fts, 'DiffviewFiles') then -- Diffview's changes screen (its graph window doesn't count)
    local ok, lib = pcall(require, 'diffview.lib')
    local view = ok and lib.tabpage_to_view(tab) or nil
    local rev = view and view.rev_arg
    if rev then return 'Git: commit ' .. rev:gsub('%^!$', '') end
    return 'Git: changes'
  end
  for _, ft in ipairs(fts) do
    if git_names[ft] then return git_names[ft] end
  end
end

local function file_label(tab)
  local wins = vim.tbl_filter(function(w) return vim.api.nvim_win_get_config(w).relative == '' end, vim.api.nvim_tabpage_list_wins(tab))
  local modified = false
  for _, w in ipairs(wins) do
    modified = modified or vim.bo[vim.api.nvim_win_get_buf(w)].modified
  end
  local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(vim.api.nvim_tabpage_get_win(tab)))
  name = name == '' and '[No Name]' or vim.fn.pathshorten(vim.fn.fnamemodify(name, ':~:.'))
  return (#wins > 1 and #wins .. ' ' or '') .. (modified and '+ ' or '') .. name
end

function M.render()
  local parts = {}
  local current = vim.api.nvim_get_current_tabpage()
  for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local label = (git_label(tab) or file_label(tab)):gsub('%%', '%%%%')
    parts[#parts + 1] = (tab == current and '%#TabLineSel#' or '%#TabLine#') .. '%' .. i .. 'T ' .. label .. ' '
  end
  return table.concat(parts) .. '%#TabLineFill#%T%=%#TabLine#%999XX'
end

vim.o.tabline = "%!v:lua.require'custom.tabline'.render()"

return M
