-- The keys of the command you're typing, in a small box at the bottom right: `d a`, `s a i w`, `q a`, `2 d`...
-- It stays while Neovim is still waiting for more keys (however long you pause) and disappears the moment the
-- command is complete. Unlike 'showcmd', it also shows the keys that plugin shortcuts read (mini.ai, mini.surround).
-- How: vim.on_key records each typed key; the SafeState event ("nothing pending, waiting for the user") clears it.
-- Not in typing, terminal or command-line mode: there keys are text, not commands. <leader>tk turns it off and on.
local M = {}

local ns = vim.api.nvim_create_namespace 'pending_keys'
local keys = {}
local last_typed = '' -- Neovim reports keys typed during a plugin shortcut cumulatively ('a', then 'aw'): keep the new part
local buf, win
local enabled = true

vim.api.nvim_set_hl(0, 'PendingKeys', { fg = '#141420', bg = '#fab387', bold = true, default = true })

local function close()
  if win and vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  win = nil
end

local function show()
  if not enabled or #keys == 0 then return close() end
  local text = ' keys: ' .. table.concat(keys, ' ') .. ' '
  local width = vim.fn.strdisplaywidth(text)
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then buf = vim.api.nvim_create_buf(false, true) end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { text })
  local config = {
    relative = 'editor',
    anchor = 'SE',
    row = vim.o.lines - vim.o.cmdheight - 1, -- just above the status line
    col = vim.o.columns,
    width = width,
    height = 1,
    style = 'minimal',
    border = 'none', -- one compact line (the config's default window border is rounded)
    focusable = false,
    zindex = 1100, -- in front of which-key's menu (1000-1001), which opens at the bottom after `d`, `c`, `Space`...
    noautocmd = true,
  }
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_set_config(win, config)
  else
    win = vim.api.nvim_open_win(buf, false, config)
    vim.wo[win].winhighlight = 'Normal:PendingKeys'
  end
  -- Paint now: while Neovim waits for a key (operator pending, a plugin reading the next key) nothing else redraws
  pcall(vim.api.nvim__redraw, { win = win, valid = false, flush = true })
end

local ignored_modes = { i = true, R = true, t = true, c = true }

-- One typed chunk ('sa', '<Space>sf') → separate keys ('s', 'a' / 'Space', 's', 'f')
local function split(text)
  local out, i = {}, 1
  while i <= #text do
    local key = text:match('^<[^<>]+>', i) or text:match('^[%z\1-\127\194-\244][\128-\191]*', i) or text:sub(i, i)
    out[#out + 1] = key
    i = i + #key
  end
  return out
end

vim.on_key(function(_, typed)
  if not enabled or not typed or typed == '' then return end
  if ignored_modes[vim.api.nvim_get_mode().mode:sub(1, 1)] then return end
  local new = typed
  if last_typed ~= '' and typed:sub(1, #last_typed) == last_typed then new = typed:sub(#last_typed + 1) end
  last_typed = typed
  local chunk = {}
  for _, key in ipairs(split(vim.fn.keytrans(new))) do
    if not (key:find 'Mouse' or key:find 'Scroll' or key:find 'Drag' or key:find 'Release') then
      chunk[#chunk + 1] = key == '<Space>' and 'Space' or key
    end
  end
  -- which-key catches keys one by one (shown already), then replays them as one chunk (`s a` → 'sa'): skip the replay.
  -- Single keys always count (`d` then `d` is a real `dd`).
  local replay = #chunk > 1 and #chunk <= #keys
  for i = 1, #chunk do
    if keys[#keys - #chunk + i] ~= chunk[i] then replay = false end
  end
  if not replay then vim.list_extend(keys, chunk) end
  -- Draw now: while Neovim waits for the next key (`q` + register, a plugin reading a key after `d a`), queued
  -- code doesn't run
  pcall(show)
  -- ...and again as a NEW window once the key is handled: an operator (`d`, `c`, `y`) repaints the screen over it
  vim.schedule(function()
    close()
    pcall(show)
  end)
end, ns)

-- Command complete (or a command line opened: `:` and `/` show their own text) → clear
vim.api.nvim_create_autocmd({ 'SafeState', 'CmdlineEnter' }, {
  callback = function()
    last_typed = ''
    if #keys > 0 then
      keys = {}
      close()
    end
  end,
})

function M.toggle()
  enabled = not enabled
  keys = {}
  close()
  vim.notify('Pending keys box ' .. (enabled and 'on' or 'off'))
end

vim.keymap.set('n', '<leader>tk', M.toggle, { desc = '[T]oggle the pending [K]eys box' })

return M
