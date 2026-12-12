# shellcheck shell=bash
# put all user local apps in this script.
if [ -f ~/.local/bin/user-local-apps ]; then
	# shellcheck disable=SC1090,SC1091
	source ~/.local/bin/user-local-apps
fi
