-- The keys of the command you're typing, in a small box at the bottom right: `d a`, `s a i w`, `q a`, `2 d`...
-- Peach while Neovim is still waiting for more keys (however long you pause). When the command completes, the box
-- turns grey (`d a w`, or just `j`: what just ran) for 5 seconds, or until the next command starts.
-- While a macro is being recorded (`qa` … `q`), the box is red and shows the WHOLE macro so far, text typed in typing
-- mode included; when recording stops, it shows the finished macro in grey (exactly what `@a` will replay).
-- Unlike 'showcmd', it also shows the keys that plugin shortcuts read (mini.ai, mini.surround).
-- How: vim.on_key records each typed key; the SafeState event ("nothing pending, waiting for the user") = complete;
-- RecordingEnter/RecordingLeave frame a macro.
-- Outside a macro, not in typing, terminal or command-line mode: there keys are text, not commands.
-- <leader>tk turns it off and on.
local M = {}

local ns = vim.api.nvim_create_namespace 'pending_keys'
local keys = {} -- the command being typed
local rec -- the macro being recorded: { reg = 'a', keys = {...} }
local done -- the last completed command (or macro), shown in grey for a few seconds
local done_label -- '@a' when `done` is a macro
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
vim.api.nvim_set_hl(0, 'PendingKeysRec', { fg = '#141420', bg = '#f38ba8', bold = true, default = true })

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
  done, done_label = nil, nil
end

-- ' @a  ^ i ( Esc … ' — long macros keep their latest keys: the start is trimmed to '…'
local function render(list, label)
  local max = math.max(20, math.floor(vim.o.columns * 0.6))
  local head = ' ' .. (label and (label .. '  ') or '')
  local first = 1
  local text = head .. table.concat(list, ' ') .. ' '
  while vim.fn.strdisplaywidth(text) > max and first < #list do
    first = first + 1
    text = head .. '… ' .. table.concat(list, ' ', first) .. ' '
  end
  return text
end

local function show()
  if not enabled then return close() end
  local text, hl
  if rec then
    text, hl = render(rec.keys, '@' .. rec.reg), 'Normal:PendingKeysRec'
  elseif #keys > 0 then
    text, hl = render(keys), 'Normal:PendingKeys'
  elseif done then
    text, hl = render(done, done_label), 'Normal:PendingKeysDone'
  else
    return close()
  end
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

local function show_done(list, label)
  stop_done()
  done, done_label = list, label
  done_timer = vim.uv.new_timer()
  done_timer:start(DONE_SECONDS * 1000, 0, vim.schedule_wrap(function()
    stop_done()
    if #keys == 0 and not rec then close() end
  end))
end

local ignored_modes = { i = true, R = true, t = true, c = true }

-- Readable names: <Esc> → Esc, <CR> → Enter, <C-d> → Ctrl+d, <M-x> → Alt+x
local names = { ['<CR>'] = 'Enter', ['<BS>'] = 'Backspace', ['<lt>'] = '<', ['<Space>'] = 'Space' }
local function pretty(key)
  if names[key] then return names[key] end
  local ctrl = key:match '^<C%-(.+)>$'
  if ctrl then return 'Ctrl+' .. (#ctrl == 1 and ctrl:lower() or ctrl) end -- Neovim says <C-D>; docs write Ctrl+d
  local alt = key:match '^<[MA]%-(.+)>$'
  if alt then return 'Alt+' .. alt end
  return key:match '^<(.+)>$' or key
end

-- One typed chunk ('sa', '<Space>sf') → separate readable keys ('s', 'a' / 'Space', 's', 'f'), mouse events left out
local function split(text)
  local out, i = {}, 1
  while i <= #text do
    local key = text:match('^<[^<>]+>', i) or text:match('^[%z\1-\127\194-\244][\128-\191]*', i) or text:sub(i, i)
    -- <Ignore>: an invisible marker Neovim stores inside recorded macros; means nothing to the reader
    if not (key:find 'Mouse' or key:find 'Scroll' or key:find 'Drag' or key:find 'Release' or key == '<Ignore>') then
      out[#out + 1] = pretty(key)
    end
    i = i + #key
  end
  return out
end

-- Add a report's keys to `list`; a multi-key report repeats the keys shown so far at its start: only what comes after
-- the overlap is new. Returns the number of keys added.
local function add(list, chunk)
  local overlap = 0
  if #chunk > 1 then
    for k = math.min(#list, #chunk), 1, -1 do
      local match = true
      for i = 1, k do
        if list[#list - k + i] ~= chunk[i] then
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
  for i = overlap + 1, #chunk do
    list[#list + 1] = chunk[i]
  end
  return #chunk - overlap
end

-- First keys of commands that wait for more: drawn in peach at once (Neovim runs no queued code while waiting for a
-- register, a character or a count). Any other first key (`j`, `x`, `u`...) completes on its own: no peach flash,
-- it goes straight to grey.
local waits_for_more = {}
for key in ('d c y g z s q f F t T r m \' ` @ " < > = [ ] Z Space Ctrl+w 1 2 3 4 5 6 7 8 9'):gmatch '%S+' do
  waits_for_more[key] = true
end

local function redraw_soon()
  -- ...again as a NEW window once the key is handled: an operator (`d`, `c`, `y`) repaints the screen over the box
  vim.schedule(function()
    close()
    pcall(show)
  end)
end

vim.on_key(function(_, typed)
  if not enabled or not typed or typed == '' then return end
  if not rec and ignored_modes[vim.api.nvim_get_mode().mode:sub(1, 1)] then return end
  local now = vim.uv.hrtime()
  local same_press = now - last_report < BURST_NS
  last_report = now
  if same_press then return end
  local chunk = split(vim.fn.keytrans(typed))
  if rec then -- recording a macro: every key counts, typing mode included
    if add(rec.keys, chunk) > 0 then
      pcall(show)
      redraw_soon()
    end
    return
  end
  local first = #keys == 0
  if add(keys, chunk) == 0 then return end
  if first then stop_done() end -- a new command starts: the grey box of the previous one goes
  -- Draw now: while Neovim waits for the next key (`q` + register, a plugin reading a key after `d a`), queued
  -- code doesn't run. Not for a first key that completes on its own (`j`): it would flash peach before turning grey.
  if not first or waits_for_more[keys[1]] then pcall(show) end
  redraw_soon()
end, ns)

-- Command complete → its keys in grey for a few seconds
vim.api.nvim_create_autocmd('SafeState', {
  callback = function()
    if #keys == 0 then return end
    show_done(keys)
    keys = {}
    pcall(show)
  end,
})

-- A macro: from `qa` on the box shows it growing; at `q` the finished macro (as Neovim stored it) turns grey
vim.api.nvim_create_autocmd('RecordingEnter', {
  callback = function()
    keys = {}
    stop_done()
    rec = { reg = vim.fn.reg_recording(), keys = {} }
    pcall(show)
  end,
})

vim.api.nvim_create_autocmd('RecordingLeave', {
  callback = function()
    local contents = vim.v.event.regcontents or ''
    if type(contents) == 'table' then contents = table.concat(contents, '\n') end
    local reg = vim.v.event.regname or (rec and rec.reg) or '?'
    rec, keys = nil, {}
    local macro = split(vim.fn.keytrans(contents))
    show_done(#macro > 0 and macro or { '(empty)' }, '@' .. reg)
    pcall(show)
  end,
})

-- A command line opened (`:` and `/` show their own text) → no box (except while recording: it's part of the macro)
vim.api.nvim_create_autocmd('CmdlineEnter', {
  callback = function()
    if rec then return end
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
  if enabled then pcall(show) end
  vim.notify('Pending keys box ' .. (enabled and 'on' or 'off'))
end

vim.keymap.set('n', '<leader>tk', M.toggle, { desc = '[T]oggle the pending [K]eys box' })

return M
