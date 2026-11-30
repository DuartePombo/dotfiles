-- Python environments, like VS Code's "Select Interpreter": <leader>vs lists the Miniforge conda envs (and base)
-- and venvs such as uv's .venv in the project. The selection applies to the language server (basedpyright),
-- the debugger (dap-python runs your program with it), <leader>rr and the terminal opened from Neovim (<leader>tt
-- activates the env in it: terminal.bashrc), and it is remembered per project.
return {
  'linux-cultist/venv-selector.nvim',
  dependencies = {
    'neovim/nvim-lspconfig',
    'nvim-telescope/telescope.nvim',
    'mfussenegger/nvim-dap-python',
  },
  lazy = false,
  config = function()
    require('venv-selector').setup {
      options = {
        notify_user_on_venv_activation = true,
        -- One readable column: the env's name and what it is ("this project" = a venv inside the folder Neovim was
        -- started in, e.g. uv's .venv), instead of the internal search names (cwd, miniforge_envs...)
        picker_columns = { 'marker', 'search_result' },
        on_telescope_result_callback = function(filename, source)
          local env = filename:gsub('/bin/python$', '')
          local function row(name, kind) return ('%-34s %s'):format(name, kind) end
          if source == 'miniforge_envs' then
            return row(env:match '/envs/([^/]+)$' or env, 'conda')
          elseif source == 'miniforge_base' then
            return row('base', 'conda')
          elseif source == 'cwd' or source == 'file' or source == 'workspace' then
            return row(vim.fn.fnamemodify(env, ':.'), 'this project (' .. vim.fn.fnamemodify(vim.fn.getcwd(), ':t') .. ')')
          end
          return row(vim.fn.fnamemodify(env, ':~'), source)
        end,
      },
      search = {
        miniforge_envs = {
          command = "$FD 'bin/python$' ~/miniforge3/envs --no-ignore-vcs --full-path --color never",
          type = 'anaconda',
        },
        miniforge_base = {
          command = "$FD '/python$' ~/miniforge3/bin --no-ignore-vcs --full-path --color never",
          type = 'anaconda',
        },
      },
    }
  end,
  keys = {
    { '<leader>vs', '<cmd>VenvSelect<cr>', desc = '[V]env [S]elect (Python interpreter)' },
    {
      '<leader>vi',
      function()
        local python = require('venv-selector').python()
        vim.notify(python and ('Python: ' .. python) or 'No environment selected (system python)', vim.log.levels.INFO)
      end,
      desc = '[V]env [I]nfo (active interpreter)',
    },
    { '<leader>vd', function() require('venv-selector').deactivate() end, desc = '[V]env [D]eactivate' },
  },
}
