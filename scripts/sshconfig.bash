#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2088  # the generated content keeps the
# backticks and tildes literal by design

# Generate the ssh client config file (~/.ssh/config) by writing its settings
# with one command per option so that it is always a real file and never a
# symlink. This keeps the ssh settings under version control while the file
# itself stays machine specific.
#
# The generated config is a template with placeholder hosts and identity
# files. Replace the placeholders and modify the configs as required before
# using it.
#
# Usage: sshconfig.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${SSH_CONFIG_PATH:-$HOME/.ssh/config}"

# w writes one raw line to the config.
w () {
	printf '%s\n' "$1" >> "$tmp"
}

# blank writes an empty line to the config.
blank () {
	printf '\n' >> "$tmp"
}

# host starts one ssh host block.
host () {
	printf 'Host %s\n' "$1" >> "$tmp"
}

# opt writes one ssh option indented inside a host block.
opt () {
	printf '    %s %s\n' "$1" "$2" >> "$tmp"
}

gen_sshconfig () {
	w '# This is the ssh client system-wide configuration file.  See'
	w '# ssh_config(5) for more information.  This file provides defaults for'
	w '# users, and the values can be changed in per-user configuration files'
	w '# or on the command line.'
	blank
	w '# Configuration data is parsed as follows:'
	w '#  1. command line options'
	w '#  2. user-specific file'
	w '#  3. system-wide file'
	w '# Any configuration value is only changed the first time it is set.'
	w '# Thus, host-specific definitions should be at the beginning of the'
	w '# configuration file, and defaults at the end.'
	blank
	w '# Site-wide defaults for some commonly used options.  For a'
	w '# comprehensive list of available options, their meanings and defaults,'
	w '# please see the ssh_config(5) man page.'
	blank
	w '#=== doc start ==='
	w '# Caution:'
	w "# Don't directly install this config file as it contains mainly"
	w '# placeholder configs. Instead replace placeholders and modify configs'
	w '# as required before installing.'
	blank
	w '# Examples:'
	w '# * SSH Login: `ssh <host_alias>`'
	w '# * SCP: `scp <host_alias>:<path> <dst>`'
	blank
	w '# SSH public key authentication steps:'
	w '# * Generate ssh key `ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_me -C'
	w '#   "tbd"`'
	w '# * Copy ssh key to target: `ssh-copy-id -i ~/.ssh/id_rsa_me user@host`'
	blank
	w '# Check authentication logs for any error, e.g:'
	w '# * `/var/log/auth.log`-> Debian'
	w '# * `/var/log/secure` -> CentOS'
	w '#=== doc end ==='
	blank

	w '#== dev git servers'
	w '# NOTE: using placeholder git server and its mirror urls'
	host 'code.git_server.com mirror*.git_server.com'
	opt User git
	opt IdentityFile '~/.ssh/id_rsa_git_srvr_key'
	blank

	w '#== dev build servers'
	w '# NOTE: using placeholder ips and user names'
	host 'me_dev_2 you_dev_2'
	opt HostName 192.168.0.2
	blank
	host 'me_dev_4 you_dev_4'
	opt HostName 192.168.0.4
	blank
	host 'me_dev_2 me_dev_4'
	opt User me
	opt IdentityFile '~/.ssh/id_rsa_me'
	blank
	host 'you_dev_2 you_dev_4'
	opt User you
	opt IdentityFile '~/.ssh/id_rsa_you'
	blank

	w '#== dev test servers'
	w '# NOTE: using placeholder ips and user names'
	host my_dev_ts_xx
	opt HostName 192.168.0.6
	opt User root
	opt IdentityFile '~/.ssh/id_rsa_my_dev_ts'
	blank

	w '#== ST testbed servers'
	w '# NOTE: using placeholder ips and user names'
	host my_st_ts_xx
	opt HostName 192.168.0.8
	opt User root
	opt IdentityFile '~/.ssh/id_rsa_my_st_ts'
	blank

	w '#== Others i.e. github, gitlab'
	w '# NOTE: if key was created with passphrase, then add this key to ssh-agent'
	blank
	w '# manid2 on github'
	host github.com
	opt User git
	opt IdentityFile '~/.ssh/id_rsa_md2_gh'
	blank
	w '# manid2 on gitlab'
	host gitlab.com
	opt User git
	opt IdentityFile '~/.ssh/id_rsa_md2_gl'
	blank

	w '# NOTE: To prevent trying all possible keys by ssh client use only identities'
	w '# provided on command line or in ssh_config. Ignore keys provided by ssh-agent.'
	w '# This prevents too many authentication failure error.'
	w '# To do this set `IdentitiesOnly=yes` as below.'
	blank
	host '*'
	w '    IdentitiesOnly=yes'
}

main () {
	case "${1:-}" in
	install)
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_sshconfig
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_sshconfig
		;;
	*)
		gen_usage sshconfig.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
