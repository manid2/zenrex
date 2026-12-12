---
title: "SHREX: Shell Productivity Features"
date: 2026-05-04T08:35:10+05:30
draft: false
tags: ["shell", "zsh", "bash", "productivity", "cli", "git", "automation", "dotfiles"]
categories: ["Development", "Tools", "Productivity"]
author: "Mani Kumar"
description: "A feature guide to the zenrex shell suite for bash and zsh: git shortcuts, relative symlinks, man pages in vim, dictionary search and everyday helpers."
featured_image: ""
toc: true
---

SHREX: Shell Productivity Features
----------------------------------

zenrex installs a shell suite that works in both bash and zsh. The shared
commands live in `shrex`, zsh-only extras in `zshrex` and bash-only extras
in `bashrex`, so everything below works in both shells unless noted.

This guide shows what you get and how to use it day to day.

### Installation

```bash
git clone https://github.com/manid2/zenrex.git ~/.zenrex
cd ~/.zenrex
./zenmoi install
```

An interactive install asks for your preferences, e.g. the preferred shell
next to the login shell; an unattended install applies the defaults.
Presets are available with the `ZENMOI_SHELL`, `ZENMOI_EDITOR` and
`ZENMOI_SSH` environment variables.

### Git Shortcuts

The git plugin defines over 100 aliases. The daily core:

```bash
gsas                 # git status
gacmm "Fix login"    # git add . && git commit -m "Fix login"
gpsu                 # git push -u origin <current-branch>
```

A typical workflow shrinks from three commands to two:

```bash
# before
git add .
git commit -m "Add user authentication"
git push -u origin feature/auth

# after
gacmm "Add user authentication"
gpsu
```

Handy aliases beyond the core: `gd` (diff), `gds` (staged diff), `gpl`
(pull), `gfa` (fetch all), `gg` (git grep) and `gcho`/`gchb` (checkout /
new branch). Run `aliasg git` any time to search all git aliases.

#### Branch helpers

```bash
gchd    # toggle between related branches: feature <-> feature-debug,
        # or main <-> dev
gbpr    # delete local branches whose remote is gone
```

`gchd` is made for debugging: jump to a `-debug` branch, test, and jump
back without polluting your feature branch. `gbpr` cleans up after
deleted merge requests.

#### Review merge requests in the terminal

```bash
gmr origin 123    # check out GitLab MR !123 as a local branch
gpr origin 456    # same for GitHub PR #456
```

Relative Symlinks
-----------------

Symlinks into `~/.local` should be relative so they keep working when the
home or project tree moves, but computing `../../..` paths by hand is
tedious. The `lnr` plugin does it for you:

```bash
lnrb ~/projects/mytool/bin/mytool    # link into ~/.local/bin
lnrl libmytool.so                    # link into ~/.local/lib
lnrm mytool.1                        # link into man page paths
lnrtsaf ~/projects/mytool/share      # link a whole tree, keeping its
                                     # hierarchy
```

Every command has an `f` variant that replaces an existing link, e.g.
`lnrbf`.

Man Pages in Vim
----------------

Read man pages with full vim navigation: `/` to search, `y` to yank
examples, splits to keep the page open while you work.

```bash
vman bash      # man page in vim
nman git       # man page in neovim
yman printf    # man page in a GUI viewer
```

All three complete on the command line exactly like `man`.

Dictionary Search
-----------------

In zsh, press `Alt+[` then `s` to search the system dictionary with fzf:
type to fuzzy-match words, preview definitions live, mark several words
with `Tab` and press `Enter` to copy them all to the clipboard. Ideal
while writing documentation.

ZSH Extras
----------

* `autocd`: type a directory name to cd into it, no `cd` needed.
* Leading space hides a command from history, perfect for secrets:

```bash
 export API_KEY="secret"    # not saved to history
```

* Context-aware completion with a selectable menu, e.g. `vim` completion
  skips object files.
* Keybindings: `Ctrl+X Alt+T` starts tmux, `Ctrl+X Alt+S` reloads
  `~/.zshrc`, `Ctrl+X E` expands the word under the cursor.

Everyday Helpers
----------------

Timestamps for logs, backups and filenames:

```bash
dtz   # 2026-05-04T08:35:10+0530
dtymd # 2026-05-04
dtts  # 2026-05-04-08-35-10
dtts3 # 20260504083510123456789 (nanoseconds)
```

tmux sessions:

```bash
tml         # list sessions
tma         # attach
tmns work   # new session named work
tmks work   # kill session
```

Navigation:

```bash
mydp    # cd to ~/mydocs workspace
myrp    # cd to ~/myrepos workspace
cdgp    # cd to the git repository root from any depth
```

Plus colour support for `ls`, `grep` and `diff`, and coloured man pages
via `LESS_TERMCAP` settings.

Adding a Plugin
---------------

Drop a new plugin directory into `~/.config/shrex/plugins/` with a
`<name>.plugin.sh` (or `.plugin.bash`/`.plugin.zsh`) file; it is loaded
automatically on the next shell start:

```bash
mkdir -p ~/.config/shrex/plugins/myplugin
cat > ~/.config/shrex/plugins/myplugin/myplugin.plugin.sh << 'EOF'
# My custom plugin
my_function () {
    echo "Hello from my plugin!"
}
EOF
```

Discussion
----------

What productivity innovations have you built into your shell? Share your
favorite aliases and functions in the comments below!
