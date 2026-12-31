# shellcheck shell=bash disable=SC1090,SC2034,SC2059
# zsh plugins file, to be sourced into ~/.zshrc

enable_plugins() {
	local plugin_dirs=(
		"$HOME/.local/share"
		"$SYS_PREFIX/share"
	)

	local plugins=(
		"zsh-autosuggestions/zsh-autosuggestions.zsh"
		"zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
	)

	for plugin in "${plugins[@]}"; do
		for plugin_dir in "${plugin_dirs[@]}"; do
			[[ -d "$plugin_dir" ]] || continue

			if [[ -f "$plugin_dir/$plugin" ]]; then
				source "$plugin_dir/$plugin"
				break
			fi
		done
	done
}

enable_command_not_found() {
	if [[ -f /etc/zsh_command_not_found ]]; then
		source /etc/zsh_command_not_found
		return 0
	fi

	if [[ "$SYS_NAME" == "Darwin" ]]; then
		HB_CNF_HANDLER="$(brew --repository)/Library/Homebrew/command-not-found/handler.sh"
		[[ -f "$HB_CNF_HANDLER" ]] && source "$HB_CNF_HANDLER"
	fi
}

enable_plugins
enable_command_not_found

source_plugins "zsh"
