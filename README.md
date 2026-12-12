zenrex
======

Named after the T-Rex, `zenrex` is the apex predator of terminals: a fast
and portable command line workspace. It is a family of tools, each ruling
its own domain:

* __shrex__ - shell scripts suite with __zshrex__ for zsh and __bashrex__
  for bash: aliases, functions, completions and plugins.
* __vimrex__ - the Vim/Neovim editor suite: keymaps, async git statusline
  and AI-assisted editing.

Install
-------

Run the installer from the repository root directory:

```bash
./zenmoi install
```

zenmoi installs the components in three ways:

* The home rc files such as `~/.gitconfig`, `~/.bashrc`, `~/.zshrc` and
  `~/.tmux.conf` are __generated__ as real files by the scripts in
  `scripts/`, with one command per setting. Real files cannot break like
  symlinks and the settings stay under version control instead of hand
  edited copies that go stale with tool updates. A config is only
  generated when its tool is installed, e.g. `~/.quiltrc` only with
  `quilt`, and settings of optional tools are skipped when missing, e.g.
  the git-delta pager.
* The hand written vimrex editor configs in `dot-config/nvim` are copied
  by `scripts/vimrex.bash` for the selected editor: vim, nvim or both.
  With both the vim configs are linked to the nvim configs so that the
  editors share the same files.
* The remaining hand written configs are symlinked: the directories in
  `dot-config/` into `$XDG_CONFIG_HOME` and the custom executables in
  `dot-local/bin/` into `~/.local/bin`.

Every installed file is tracked in the state store at
`${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed`, following the XDG
Base Directory Specification.

A user has one login shell, e.g. bash, and may prefer a different shell,
e.g. zsh, and a preferred editor: vim, nvim or both. The rc of the login
shell is always installed and the preferred shell is added when it
differs. An interactive install asks for such preferences, an unattended
install applies the defaults without asking. Preferences can also be
preset with the environment variables `ZENMOI_SHELL`, `ZENMOI_EDITOR` and
`ZENMOI_SSH`. An existing file is only replaced after asking, else it is
skipped.

Each component can also be installed or removed alone with its script,
e.g. `scripts/tmux.bash install|uninstall` or
`scripts/vimrex.bash install both`.

Uninstall
---------

Run the uninstaller from the repository root directory:

```bash
./zenmoi uninstall
```

Only the files recorded in the state store are removed: the links and the
generated configs that were not modified after generation, modified files
are kept. The actions of a failed install are reverted and the new state
is persisted only after all actions succeeded.

Tests
-----

Run the tests on the OS:

```bash
bash tests/run.bash
```

Or run them inside the ubuntu test container with podman compose, or
without it:

```bash
podman compose run --rm tests
```

```bash
podman build -f Containerfile -t zenrex-tests .
podman run --rm zenrex-tests
```

The GitHub Actions CI workflow in `.github/workflows/ci.yml` runs the
same tests with podman on every push and pull request.

Examples
--------

Unattended install applying the defaults, e.g. in a setup script:

```bash
./zenmoi install < /dev/null
```

Unattended install with preset preferences:

```bash
ZENMOI_EDITOR=nvim ./zenmoi install < /dev/null
```

Generate a single config, the tool must be installed:

```bash
scripts/quiltrc.bash install
```

Inspect what is installed and remove it again:

```bash
cat "${XDG_STATE_HOME:-$HOME/.local/state}/zenmoi/installed"
./zenmoi uninstall
```

License
-------

Licensed under the Apache License, Version 2.0. See the [LICENSE](LICENSE)
file for details.
