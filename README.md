zenrex
======

A fast, portable, and modular developer environment toolkit.

Named after the T-Rex, zenrex is a collection of configurations, settings, and
automation scripts for building a productive developer environment.

It brings together carefully crafted configurations for developer tools, along
with scripts to install, customize, and configure them. From shells and
editors to terminal utilities and development tools, zenrex helps you set up
and maintain a consistent development environment across machines.

Its modular design lets you adopt the entire collection or pick only the
components you need.

Why zenrex?
---

Setting up a productive development environment involves more than installing
tools. It means configuring them, integrating them, and keeping those
configurations consistent as your environment evolves.

zenrex simplifies this process:

- __Curated configs__ — Ready-to-use defaults and tweaks for developer tools.
- __Automated provisioning__ — Scripts that fetch, install, and wire up
  utilities.
- __Modular pieces__ — Add or remove individual tool setups independently.
- __Portable workspaces__ — Recreate your preferred stack across machines.
- __Version-tracked changes__ — Keep setups maintainable and current.
- __Safe file handling__ — Record managed files, guard existing dotfiles, and
  keep custom edits.
- __XDG-compliant__ — Respect standard config, data, and state directory
  layouts.
- __Scriptable runs__ — Work seamlessly in both interactive prompts and
  unattended installs.

How to Use?
---

`zenmoi` is the script to install & uninstall the zenrex's components:

```bash
cd zenrex
./zenmoi install   # or uninstall, reinstall
```

You can also install or uninstall individual components:

```bash
scripts/config/gitconfig.bash install
scripts/config/shrex.bash install zsh
scripts/config/vimrex.bash install both
```

The installer configures your shell, editor, and developer tools. It copies
the hand edited configurations from `configs/` into their destinations, the
executables from `bins/` into `~/.local/bin` and generates the git, shell rc
and editor configs with the scripts in `scripts/config/`. Nothing is
symlinked, every installed file is a real file. A configuration is only
installed when its tool is available, a missing tool is reported so it can
be installed and the install run again.

During interactive installation, choose your preferred shell (`bash` or
`zsh`) and editor (`vim`, `nvim`, or `both`). An unattended install applies
the defaults instead of asking, either with the `--unattended` option or by
presetting preferences with `ZENMOI_SHELL` and `ZENMOI_EDITOR`. Existing
files are never overwritten without permission, a config that is kept is
never recorded in the state store so zenmoi leaves it alone from then on.

Installing and uninstalling is safe: an existing config is either kept or
replaced with the user's permission, and a replaced file is backed up first.
The install saves the state of the installed files to the persistent data at
`${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed` and the uninstall reads
this data to remove only the files installed by zenmoi. Modified
configurations are preserved and failed installations are rolled back.

### Two way sync

The installed configs and the zenrex repo are synced in both directions.
The state store is a CSV table with one record per installed file and the
columns: type, source and destination, and the baseline store next to it
records the sha256 of the content both sides agreed on at the last install,
pull, push or sync. Comparing both sides with that baseline tells the
direction of every change, and `zenmoi status` reports each component as
in sync, local change, zenrex change, conflict or missing. The one way
diffs show the changes of one side: `zenmoi repo` the zenrex changes
that a push writes to the installed files and `zenmoi home` the local
changes that a pull applies to zenrex:

```bash
./zenmoi status # show the sync direction of the installed files
./zenmoi repo   # show the diff from zenrex to the installed files
./zenmoi home   # show the diff from the installed files to zenrex
```

The installed configs are meant to be freely edited and adapted on each
machine, and the zenrex repo is meant to be edited on any machine:

```bash
./zenmoi pull   # apply the changes of the installed files to zenrex
./zenmoi push   # update the installed files with the zenrex changes
./zenmoi sync   # pull and push the changes per component
```

A component that changed on both sides conflicts and is never merged
silently: an interactive `zenmoi sync` asks which side to keep, an
unattended run only reports the conflict with the ways to resolve it, e.g.
`zenmoi reinstall` to take the zenrex side or reverting the zenrex changes
to keep the local side:

```bash
./zenmoi reinstall # remove the installed components, install them again
```

A reinstall discards the local changes of the installed configs: modified
files are backed up with a `.bak` suffix first, files that zenrex also has
are removed without a backup. Only the files tracked in the state store
are ever touched, and the recorded preferences are reused.

You can edit configs on the machine and in the zenrex repo independently,
syncing diffs only when explicitly requested—unlike symlinks, which prevented
independent edits without disconnecting system configs from the repo.

The changes of the generated configs are analyzed and applied where they
can be mapped to their generator: git config keys update or add their
`cfg` lines in `scripts/config/gitconfig.bash` (tool gated keys go into
their `has_tool` blocks, the git identity stays machine specific), vimrex
suite files are copied back into `configs/nvim/` and added lines of the
shell rc files become `w` calls in `scripts/config/shrex.bash`. Changes
that cannot be mapped, e.g. structural edits of the sourced blocks, are
listed for a manual apply. Every patched generator is verified to
regenerate the config before it replaces the original.

zenmoi can be installed for the local user so it can be run from anywhere:

```bash
./zenmoi self
zenmoi status # from any directory
```

This installs only a launcher script to `~/.local/bin/zenmoi` that runs
the zenmoi of the zenrex repo whose path is recorded in
`${XDG_STATE_HOME:-~/.local/state}/zenmoi/repo`.

The state store can be emptied to start a fresh install, the installed files
are kept and the next `zenmoi install` records them again:

```bash
./zenmoi clear
```

### Examples

Unattended install applying the defaults, e.g. in a setup script:

```bash
./zenmoi install --unattended
```

Unattended install with preset preferences:

```bash
ZENMOI_EDITOR=nvim ./zenmoi install --unattended
```

Developer Tools
---------------

The scripts in `scripts/tools/` download developer tools and utilities,
and setup their configurations, `zenmoi` installer can then run to further
configure:

- `scripts/tools/sys_packages.bash` — Install system packages with `apt` on
  Linux and homebrew on macOS, must be run as root.
- `scripts/tools/sys_setup.bash` — Setup system executables, e.g. copy
  `tmxr` from `bins/` into `/usr/local/bin` when run as root, otherwise
  into `~/.local/bin`.
- `scripts/tools/downloads.bash` — Download developer tools and version
  managers into user directories, e.g. vim-plug, tpm, nvm, rvm.
- `scripts/tools/setup.bash` — Setup user configurations, e.g. install vim
  and tmux plugins, link `fd`, `bat` and `fzf`, and generate uv shell
  completions.

macOS
-----

On macOS the GNU utilities from homebrew are preferred over the builtin BSD
utilities. The g-prefixed GNU utilities from the homebrew prefix are
symlinked over the builtin ones in `/usr/local/bin`, e.g.
`/usr/local/bin/find -> /opt/homebrew/bin/gfind`, so they take precedence
in `$PATH`. This is setup by `install_brew_packages` in
`scripts/tools/packages.bash`.

Tests
-----

Run the tests:

```bash
# Using shell scripts
bash tests/run.bash

# Using podman compose
podman compose run --rm tests

# Using podman build & run
podman build -f Containerfile -t zenrex-tests .
podman run --rm zenrex-tests
```

### Run the lint checks

The pre-commit hooks run `shellcheck` for bash scripts, `zsh-lint` for zsh
scripts and `markdownlint` for markdown files. Setup the tools once:

```bash
# pre-commit hook runner, provides shellcheck
pip3 install --user pre-commit
# markdownlint for the markdown files
npm install
# zsh-lint for the zsh files
go install github.com/z-shell/zsh-lint/cmd/zsh-lint@latest
# install the git hooks
pre-commit install
```

Then run the checks on all files:

```bash
pre-commit run --all-files
```

License
-------

Licensed under the Apache License, Version 2.0. See the [LICENSE](LICENSE)
file for details.
