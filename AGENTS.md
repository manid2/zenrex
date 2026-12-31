AGENTS.md
=========

zenrex is a modular developer toolkit installing shell, editor, and tool configs
into `$HOME` as real file copies via `./zenmoi install`.

Commands
---

```bash
pre-commit run --all-files  # runs linters
bash tests/run.bash         # runs tests

```

## Layout

* `zenmoi`: CLI (`install`, `self`, `uninstall`, `reinstall`, `clear`, `status`, `repo`, `home`, `pull`, `push`, `sync`; global `--unattended`). State lives under `${XDG_STATE_HOME:-~/.local/state}/zenmoi/`: `installed` (CSV: type, source, destination), `repo` (launcher repo path), and `baseline` (sha256 snapshots).
* `configs/`: Verbatim copies at install time (e.g., `lynxrc` -> `~/.lynxrc`, `tmux.conf` -> `~/.tmux.conf`, `shrex`/`bashrex`/`zshrex` -> `$XDG_CONFIG_HOME` / `~/.config`).
* `bins/`: Executables copied to `~/.local/bin`.
* `scripts/config/`: Generators (`gitconfig.bash`, `shrex.bash`, `vimrex.bash` using `configs/nvim`) + `common.bash`.
* `scripts/tools/`: Tool/package setup scripts (e.g., `downloads.bash`).

## Environment Variables

| env var | description |
| --- | --- |
| `ZENMOI_SHELL` | Preset preferred shell for interactive/unattended install |
| `ZENMOI_EDITOR` | Preset preferred editor (`vim`, `nvim`, or both) |

## Rules

* **Linting**: Never invoke linters directly; use `pre-commit`.
* **Generator contract**: Commands `install`, `uninstall`, `list`, `regen`, `diff`, `apply`; exit codes `0` (done), `1` (error), `2` (skipped). `regen` writes to a mirror dir; `diff` compares against regeneration; `apply` maps changes back (reporting unmapped edits for manual apply). Install only when the target tool exists; `uninstall` always removes.
* **Install modes**: Interactive prompts for shell and editor; `--unattended` or `/dev/null` stdin uses defaults (login shell, `vim`).
* **2-way sync**: Both machine configs and repo files can diverge. `status` classifies states (`in sync`, `local change`, `zenrex change`, `conflict`, `missing`); `repo` diffs repo -> installed (`push`); `home` diffs installed -> repo (`pull`); `sync` applies non-conflicting changes per component and reports both-side edits as conflicts.
* **Bash style**: `set -e`, tab indentation, `.bash` suffix in `scripts/`, reuse `scripts/config/common.bash`.
