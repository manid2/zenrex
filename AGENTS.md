AGENTS.md
=========

zenrex is a fast, portable, and modular developer environment toolkit: shell,
editor and tool configs installed into `$HOME` as real file copies by
`./zenmoi install`.

Commands
---

```bash
# runs pre-commit checks
pre-commit run --all-files

# runs tests
bash tests/run.bash
```

Layout
------

* `zenmoi` - is the installer CLI with the commands `install`, `self`,
  `uninstall`, `reinstall`, `clear`, `status`, `repo`, `home`, `pull`,
  `push` and `sync`, and the global `--unattended` option that runs
  without asking.
  It tracks every installed file in its state store at
  `${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed` as a CSV table
  (type, source, destination) and records the zenrex repo path for
  the `~/.local/bin/zenmoi` launcher in
  `${XDG_STATE_HOME:-~/.local/state}/zenmoi/repo`. The baseline store at
  `${XDG_STATE_HOME:-~/.local/state}/zenmoi/baseline` records the sha256
  of the content both sides agreed on at the last install, pull, push or
  sync: `status`, `repo` and `home` compare the installed files with
  their zenrex sources or, for the generated configs, with a fresh
  regeneration, and with the baseline to report the direction of every
  change (in sync, local change, zenrex change, conflict or missing):
  `repo` shows the one way diff from zenrex to the installed files,
  what push applies, and `home` the one from the installed files to
  zenrex, what pull applies. `pull` applies the changes of the
  installed files to zenrex, `push` updates the installed files with
  the zenrex changes and `sync` does either per component,
  reporting components that changed on both sides as conflicts. For the
  generated configs zenmoi dispatches to the `list`, `regen` and `apply`
  commands of their generator scripts.
* `configs/` holds the component configurations that are copied verbatim
  into their destinations at install time, e.g. `configs/lynxrc` to
  `~/.lynxrc`, `configs/tmux.conf` to `~/.tmux.conf` and the shell suites
  `shrex` (common), `bashrex` (bash) and `zshrex` (zsh) to
  `$XDG_CONFIG_HOME` (default `~/.config`).
* `bins/` holds the executables that are copied into `~/.local/bin`.
* `scripts/config/` holds the config generator scripts:
  `gitconfig.bash` (git config from the available tools),
  `shrex.bash` (bash and zsh rc files) and `vimrex.bash` (vim and nvim
  configs from `configs/nvim`), with their shared helpers in
  `scripts/config/common.bash`.
* `scripts/tools/` holds the scripts that download and setup developer
  tools, packages and system environments, e.g. `downloads.bash`.

Rules
-----

* Nothing is symlinked at install time, every installed file is a real
  file. Only the git config, the shell rc files and the vim rc configs
  are __generated__ by the scripts in `scripts/config/`; all other
  components are copied from `configs/` and `bins/`.
* Generator scripts take the commands `install`, `uninstall`, `list`,
  `regen`, `diff` and `apply` and report with exit codes 0 (done), 1
  (error) and 2 (skipped). `list` prints the destination files with
  their repo source, `regen` regenerates the config into a mirror
  directory at its absolute destination path, `diff` shows the changes
  against a fresh regeneration and `apply` syncs the changes of an
  installed config back into the generator script and its configs,
  verified against a regeneration. A config is only installed when its
  tool is available, e.g. `~/.lynxrc` only when `lynx` is available,
  but the uninstall command always removes it.
* An interactive install asks for preferences, e.g. the preferred shell
  next to the login shell and the preferred editor (vim, nvim or both);
  an unattended install, either run with the `--unattended` option or
  with stdin from `/dev/null`, applies the defaults, e.g. the login
  shell and vim. Preferences can be preset with the environment
  variables `ZENMOI_SHELL` and `ZENMOI_EDITOR`.
* The installed configs are meant to be edited on each machine and the
  zenrex repo on any machine: `zenmoi status` shows the direction of
  every change, `zenmoi repo` and `zenmoi home` show the one way diffs,
  `zenmoi pull` copies the
  changes of the installed configs back into the repo for committing,
  `zenmoi push` updates the installed files with the zenrex changes and
  `zenmoi sync` does either per component. The generators analyze the
  changes of their generated configs and apply them to their scripts
  and configs where they can be mapped, e.g. gitconfig keys to cfg
  lines and vimrex files back to `configs/nvim/`; changes that cannot
  be mapped are reported for a manual apply.
* Bash scripts use `set -e`, tab indentation and the `.bash` extension in
  `scripts/`. Follow the structure of the generator scripts in
  `scripts/config/` and share their helpers from
  `scripts/config/common.bash`.
