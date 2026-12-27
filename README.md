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
./zenmoi install # or uninstall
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
`zsh`) and editor (`vim`, `nvim`, or `both`). For unattended installation,
use defaults or preset preferences with `ZENMOI_SHELL` and `ZENMOI_EDITOR`.
Existing files are never overwritten without permission.

Installing and uninstalling is safe: an existing config is either kept or
replaced with the user's permission, and a replaced file is backed up first.
The install saves the state of the installed files to the persistent data at
`${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed` and the uninstall reads
this data to remove only the files installed by zenmoi. Modified
configurations are preserved and failed installations are rolled back.

The state store is a CSV table with one record per installed file and the
columns: type, source and destination. No checksums are recorded: `zenmoi
status` compares the installed files with their zenrex sources or, for the
generated configs, with a fresh regeneration and reports each one as in
sync, diverged or missing, `zenmoi diff` shows the changes themselves:

```bash
./zenmoi status # show the sync state of the installed files
./zenmoi diff   # show the changes of the installed files
```

The installed configs are meant to be freely edited and adapted on each
machine. Their changes can be applied back into the zenrex repo for
committing:

```bash
./zenmoi apply        # apply the changes of the installed files to zenrex
./zenmoi sync         # list the changed configs and apply them to zenrex
```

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
./zenmoi install < /dev/null
```

Unattended install with preset preferences:

```bash
ZENMOI_EDITOR=nvim ./zenmoi install < /dev/null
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
