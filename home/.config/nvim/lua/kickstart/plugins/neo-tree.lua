-- Neo-tree is a Neovim plugin to browse the file system
-- https://github.com/nvim-neo-tree/neo-tree.nvim

return {
  'nvim-neo-tree/neo-tree.nvim',
  version = '*',
  dependencies = {
    'nvim-lua/plenary.nvim',
    'nvim-tree/nvim-web-devicons', -- not strictly required, but recommended
    'MunifTanjim/nui.nvim',
  },
  lazy = false,
  keys = {
    { '\\', ':Neotree reveal<CR>', desc = 'NeoTree reveal', silent = true },
  },
  opts = {
    default_component_configs = {
      -- Git status on the right, VS Code's letters: U new file (untracked), A added, M changed, D deleted, R renamed,
      -- ! conflict, then ✓ when the change is staged (ready to commit). Colours: init.lua (tokyonight on_highlights).
      git_status = {
        symbols = {
          added = 'A', deleted = 'D', modified = 'M', renamed = 'R', untracked = 'U', ignored = '',
          unstaged = '', staged = '✓', conflict = '!',
        },
      },
    },
    filesystem = {
      -- Everything is shown (dotfiles, .git, .venv, caches): what git ignores is grey.
      filtered_items = { hide_dotfiles = false, hide_gitignored = false },
      window = {
        mappings = {
          ['\\'] = 'close_window',
        },
      },
    },
  },
}
