AGENTS.md
=========

Instructions for AI coding agents working on this repository.

zenrex is a portable command line workspace: shell, editor and tool
configurations installed into `$HOME` with `./zenmoi install` and removed
with `./zenmoi uninstall`. Keep changes small, scripted and lint clean.

Layout
------

* `zenmoi` - install and uninstall the configurations, it tracks every
  installed file in its state store at
  `${XDG_STATE_HOME:-~/.local/state}/zenmoi/installed`.
* `dot-*` prefixed files at the root map to `$HOME` dotfiles, e.g.
  `dot-coloritrc` to `~/.coloritrc` (remaining files are symlinked).
* `dot-config/` maps to `$XDG_CONFIG_HOME` (default `~/.config`), with the
  shell suites in `shrex` (common), `bashrex` (bash) and `zshrex` (zsh).
  The `nvim` configs are hand written and installed as copies for the
  selected editor by `scripts/vimrex.bash`.
* `dot-local/bin/` maps to `~/.local/bin`.
* `configs/` holds system level configurations that need root.
* `scripts/` holds bash utility scripts, named after their tool, e.g.
  `gitconfig.bash`.

Rules
-----

* Home configurations such as `~/.gitconfig`, `~/.zshrc` and `~/.tmux.conf`
  are __generated__ by scripts in `scripts/` so they stay real files on each
  machine, never symlinks. To change a configuration, edit its generator
  script; do not hand edit files in `$HOME`.
* Generator scripts take the commands `install` and `uninstall` and report
  with exit codes 0 (done), 1 (error) and 2 (skipped). A config is only
  generated when its tool is installed, e.g. `~/.quiltrc` only when `quilt`
  is available, but the uninstall command always removes it.
* An interactive install asks for preferences, e.g. the preferred shell
  next to the login shell and the preferred editor (vim, nvim or both);
  an unattended install applies the defaults, e.g. the login shell and
  vim. Preferences can be preset with the environment variables
  `ZENMOI_SHELL`, `ZENMOI_EDITOR` and `ZENMOI_SSH`.
* Bash scripts use `set -e`, tab indentation and the `.bash` extension in
  `scripts/`. Follow the structure of the generator scripts in `scripts/`
  and share their helpers from `scripts/common.bash`.
* Bash scripts must pass `shellcheck` and zsh scripts must pass `zsh-lint`
  (<https://github.com/z-shell/zsh-lint>) as shellcheck does not support
  zsh. Install it with
  `go install github.com/z-shell/zsh-lint/cmd/zsh-lint@latest`. Markdown
  files must pass `markdownlint`. Run `pre-commit run --all-files` (or
  `npm run lint`) before committing; fix all findings.
* Commit messages use an imperative one-line subject.

Verification
------------

After changes, run:

```bash
pre-commit run --all-files
bash -n zenmoi scripts/*.bash
bash tests/run.bash
```

The tests can also run in the ubuntu test container with
`podman compose run --rm tests`, the CI uses the same `Containerfile`.

Never push commits without the user verifying the changes locally first.
