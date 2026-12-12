#!/usr/bin/env bash

# Generate the tmux config file (~/.tmux.conf) by writing its settings with
# one command per option so that it is always a real file and never a symlink.
# This keeps the tmux settings under version control while the file itself
# stays machine specific.
#
# The config is only generated when tmux is installed on this system.
#
# Usage: tmux.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${TMUX_CONF_PATH:-$HOME/.tmux.conf}"

# w writes one raw line to the config.
w () {
	printf '%s\n' "$1" >> "$tmp"
}

# blank writes an empty line to the config.
blank () {
	printf '\n' >> "$tmp"
}

# note writes one comment line to the config.
note () {
	printf '# %s\n' "$1" >> "$tmp"
}

# set_opt writes one tmux option with its native 'set' command syntax.
set_opt () {
	printf 'set -g %s\n' "$*" >> "$tmp"
}

# setw_opt writes one tmux window option with 'setw'.
setw_opt () {
	printf 'setw -g %s\n' "$*" >> "$tmp"
}

# set_option writes one tmux option with its long 'set-option' command.
set_option () {
	printf 'set-option -g %s\n' "$*" >> "$tmp"
}

# bind_key writes one tmux key binding with its native 'bind' command.
bind_key () {
	printf 'bind %s\n' "$*" >> "$tmp"
}

# run_cmd writes one tmux 'run' command.
run_cmd () {
	printf "run '%s'\n" "$1" >> "$tmp"
}

gen_tmux () {
	set_opt 'default-terminal "tmux-256color"'
	setw_opt 'mode-keys vi'
	blank

	w '#--- plugins - begin ---'
	set_opt "@plugin 'tmux-plugins/tpm'"
	set_opt "@plugin 'tmux-plugins/tmux-resurrect'"
	w '#--- plugins - end   ---'
	blank

	set_opt 'mouse off'
	blank

	note 'Show pane numbers for this milliseconds'
	set_opt 'display-panes-time 4000'
	blank

	note 'Set status style'
	set_option 'status-style fg=green,bg=terminal'
	set_option 'window-status-current-style fg=orange'
	blank

	note 'Set new panes to open in current directory'
	bind_key 'c new-window -c "#{pane_current_path}"'
	# Produces: bind '"' split-window -c "#{pane_current_path}"
	# shellcheck disable=SC1003  # the quotes produce the tmux syntax
	bind_key "'\"' split-window -c \"#{pane_current_path}\""
	bind_key '% split-window -h -c "#{pane_current_path}"'
	blank

	note 'Set keybindings'
	# shellcheck disable=SC1003  # the backslash continues the tmux command
	bind_key '-T copy-mode-vi y send-keys -X copy-pipe-and-cancel \'
	w "  'xclip -in -selection clipboard'"
	blank

	note 'Set scroll history'
	set_opt 'history-limit 10000'
	blank

	note 'Initialize TMUX plugin manager'
	note 'NOTE Keep this line at the very bottom of tmux.conf'
	# shellcheck disable=SC2088  # the generated tmux config needs the ~
	run_cmd '~/.tmux/plugins/tpm/tpm'
}

main () {
	case "${1:-}" in
	install)
		require_tool tmux "$conf"
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_tmux
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_tmux
		;;
	*)
		gen_usage tmux.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
