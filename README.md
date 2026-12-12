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
scripts/tmux.bash install
scripts/tmux.bash uninstall
scripts/vimrex.bash install both
```

The installer configures your shell, editor, and developer tools. It generates
configuration files, copies them to config destinations, and symlinks the hand
edited configurations `.coloritrc` and custom executables. Only configurations
for available tools are installed.

During interactive installation, choose your preferred shell (`bash` or
`zsh`) and editor (`vim`, `nvim`, or `both`). For unattended installation,
use defaults or preset preferences with `ZENMOI_SHELL`, `ZENMOI_EDITOR`,
and `ZENMOI_SSH`. Existing files are never overwritten without permission.

Installing and uninstalling is safe: an existing config is either kept or
replaced with the user's permission, and a replaced file is backed up first.
The install saves the state of the installed files to the persistent data at
`${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed` and the uninstall reads
this data to remove only the files installed by zenmoi. Modified
configurations are preserved and failed installations are rolled back.

### Examples

Unattended install applying the defaults, e.g. in a setup script:

```bash
./zenmoi install < /dev/null
```

Unattended install with preset preferences:

```bash
ZENMOI_EDITOR=nvim ./zenmoi install < /dev/null
```

macOS Support
-------------

macOS is supported with the GNU utilities from homebrew, the builtin BSD
utilities are not used. Run `scripts/packages.bash` once to install them
with homebrew and link `find`, `grep`, `install`, `make`, `readlink`,
`realpath` and `sed` from the homebrew prefix over the builtin ones in
`/usr/local/bin`. The tests in `tests/test_gnu_utils.bash` verify the
required GNU behavior of these utilities.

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
