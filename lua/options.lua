vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

vim.o.number = true
vim.o.relativenumber = true
vim.o.mouse = 'a'
vim.o.cursorline = true
vim.o.scrolloff = 8

vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.opt.signcolumn = 'yes'
vim.opt.updatetime = 250
vim.opt.timeoutlen = 300

vim.opt.splitright = true
vim.opt.splitbelow = true

vim.opt.undofile = true
vim.opt.termguicolors = true

-- :Man (ft-man-plugin): fold manpages by section (foldmethod=indent, nest 1)
vim.g.ft_man_folding_enable = 1

-- Rounded borders on all floating windows (hover, signature, completion menu, etc.)
vim.opt.winborder = 'rounded'

-- Folding based on treesitter, starting fully unfolded
vim.o.foldmethod = 'expr'
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99

-- System clipboard integration. macOS's `*` register maps to pbcopy/pbpaste
-- directly; Linux needs `+` (unnamedplus) to hit the real clipboard instead
-- of the X11 PRIMARY selection.
local platform = require 'platform'
vim.opt.clipboard = platform.is_linux and 'unnamedplus' or 'unnamed'

-- Over SSH there's no X11/Wayland selection to hit, so `unnamedplus` alone
-- does nothing without a local clipboard tool (xclip/wl-copy) *and* a
-- forwarded display. OSC 52 sidesteps that entirely by asking the terminal
-- itself to set its clipboard, the same trick as a shell `pbcopy` wrapper
-- that prints `\033]52;c;<base64>\a`, except Neovim ships this provider
-- built in (`:h clipboard-osc52`).
--
-- Inside an OrbStack machine, though, OrbStack ships pbcopy/pbpaste that talk
-- to the Mac clipboard directly (both copy and paste, no terminal support
-- needed). Neovim only looks for pbcopy on macOS, so wire it up by hand, and
-- prefer it over OSC 52 even when the machine was entered via `ssh orb`.
local orb_bin = '/opt/orbstack-guest/bin/'
if platform.is_linux and vim.fn.executable(orb_bin .. 'pbcopy') == 1 then
  vim.g.clipboard = {
    name = 'OrbStack pbcopy',
    copy = { ['+'] = { orb_bin .. 'pbcopy' }, ['*'] = { orb_bin .. 'pbcopy' } },
    paste = { ['+'] = { orb_bin .. 'pbpaste' }, ['*'] = { orb_bin .. 'pbpaste' } },
    cache_enabled = 0,
  }
elseif platform.is_linux and vim.env.SSH_TTY then
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = {
      ['+'] = require('vim.ui.clipboard.osc52').copy '+',
      ['*'] = require('vim.ui.clipboard.osc52').copy '*',
    },
    paste = {
      ['+'] = require('vim.ui.clipboard.osc52').paste '+',
      ['*'] = require('vim.ui.clipboard.osc52').paste '*',
    },
  }
end
