-- The keys of the command you're typing, in a small box at the bottom right: `d a`, `s a i w`, `q a`, `2 d`...
-- Peach while Neovim is still waiting for more keys (however long you pause). When the command completes, the box
-- turns grey (`d a w`: what just ran) for 5 seconds, or until the next command starts. Only for
-- commands of 2+ keys: a plain `j` or `i` needs no confirmation, and every move would flash a box.
-- Unlike 'showcmd', it also shows the keys that plugin shortcuts read (mini.ai, mini.surround).
-- How: vim.on_key records each typed key; the SafeState event ("nothing pending, waiting for the user") = complete.
-- Not in typing, terminal or command-line mode: there keys are text, not commands. <leader>tk turns it off and on.
local M = {}

local ns = vim.api.nvim_create_namespace 'pending_keys'
local keys = {} -- the command being typed
local done -- the last completed command (2+ keys), shown in grey for a few seconds
local done_timer
local DONE_SECONDS = 5
-- Neovim reports one keypress in different shapes: which-key reads a key and then replays it (`g g` arrives as 'g' 'g' 'g'),
-- and keys read during a shortcut come cumulatively (`d a w`: 'a', then 'aw'; `g c c`: 'g', 'c', then 'gcc'). So: reports
-- within BURST_NS of the previous one are the same keypress (ignored), and a multi-key report only adds what goes beyond
-- the keys already shown. Real keypresses are milliseconds apart; replays come microseconds after the key.
local BURST_NS = 10e6
local last_report = 0
local buf, win
local enabled = true

vim.api.nvim_set_hl(0, 'PendingKeys', { fg = '#141420', bg = '#fab387', bold = true, default = true })
vim.api.nvim_set_hl(0, 'PendingKeysDone', { fg = '#a6adc8', bg = '#313244', default = true })

local function close()
  if win and vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  win = nil
end

local function stop_done()
  if done_timer then
    done_timer:stop()
    done_timer:close()
    done_timer = nil
  end
  done = nil
end

local function show()
  if not enabled or (#keys == 0 and not done) then return close() end
  local pending = #keys > 0
  local text = pending and (' keys: ' .. table.concat(keys, ' ') .. ' ') or (' ' .. table.concat(done, ' ') .. ' ')
  local hl = pending and 'Normal:PendingKeys' or 'Normal:PendingKeysDone'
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
  end
  vim.wo[win].winhighlight = hl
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
  local now = vim.uv.hrtime()
  local same_press = now - last_report < BURST_NS
  last_report = now
  if same_press then return end
  local chunk = {}
  for _, key in ipairs(split(vim.fn.keytrans(typed))) do
    if not (key:find 'Mouse' or key:find 'Scroll' or key:find 'Drag' or key:find 'Release') then
      chunk[#chunk + 1] = key == '<Space>' and 'Space' or key
    end
  end
  -- A multi-key report repeats the keys shown so far at its start: keep only what comes after the overlap
  local overlap = 0
  if #chunk > 1 then
    for k = math.min(#keys, #chunk), 1, -1 do
      local match = true
      for i = 1, k do
        if keys[#keys - k + i] ~= chunk[i] then
          match = false
          break
        end
      end
      if match then
        overlap = k
        break
      end
    end
  end
  if overlap >= #chunk then return end
  if #keys == 0 then stop_done() end -- a new command starts: the grey box of the previous one goes
  for i = overlap + 1, #chunk do
    keys[#keys + 1] = chunk[i]
  end
  -- Draw now: while Neovim waits for the next key (`q` + register, a plugin reading a key after `d a`), queued
  -- code doesn't run
  pcall(show)
  -- ...and again as a NEW window once the key is handled: an operator (`d`, `c`, `y`) repaints the screen over it
  vim.schedule(function()
    close()
    pcall(show)
  end)
end, ns)

-- Command complete → the keys in grey for a few seconds (2+ keys), else nothing
vim.api.nvim_create_autocmd('SafeState', {
  callback = function()
    if #keys == 0 then return end
    if #keys >= 2 then
      stop_done()
      done = keys
      done_timer = vim.uv.new_timer()
      done_timer:start(DONE_SECONDS * 1000, 0, vim.schedule_wrap(function()
        stop_done()
        if #keys == 0 then close() end
      end))
    end
    keys = {}
    pcall(show)
  end,
})

-- A command line opened (`:` and `/` show their own text) → no box
vim.api.nvim_create_autocmd('CmdlineEnter', {
  callback = function()
    keys = {}
    stop_done()
    close()
  end,
})

function M.toggle()
  enabled = not enabled
  keys = {}
  stop_done()
  close()
  vim.notify('Pending keys box ' .. (enabled and 'on' or 'off'))
end

vim.keymap.set('n', '<leader>tk', M.toggle, { desc = '[T]oggle the pending [K]eys box' })

return M
