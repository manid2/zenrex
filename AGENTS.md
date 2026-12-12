AGENTS.md
=========

Instructions for AI coding agents working on this repository.

zenrex is a portable command line workspace: shell, editor and tool
configurations installed into `$HOME` with `./install` and removed with
`./uninstall`. Keep changes small, scripted and lint clean.

Layout
------

* `install`, `uninstall` - deploy and remove configurations in `$HOME`.
* `dot-*` prefixed files at the root map to `$HOME` dotfiles, e.g.
  `dot-bashrc` to `~/.bashrc` (remaining files are symlinked).
* `dot-config/` maps to `$XDG_CONFIG_HOME` (default `~/.config`).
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
* Bash scripts use `set -e`, tab indentation and the `.bash` extension in
  `scripts/`. Follow the structure of the generator scripts in `scripts/`
  and share their helpers from `scripts/common.bash`.
* Shell scripts must pass `shellcheck` and markdown files must pass
  `markdownlint`. Run `pre-commit run --all-files` (or `npm run lint`) before
  committing; fix all findings.
* Commit messages use an imperative one-line subject.

Verification
------------

After changes, run:

```bash
pre-commit run --all-files
bash -n install uninstall scripts/*.bash
```

Never push commits without the user verifying the changes locally first.
