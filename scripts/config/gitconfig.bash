#!/usr/bin/env bash

# Generate the global git config file (~/.gitconfig) by running git config
# commands so that it is always a real file and never a symlink. This keeps
# the git settings under version control while the file itself stays
# machine specific.
#
# Settings of tools that are not installed are skipped, e.g. the pager and
# diff settings of git-delta and the filters of git-lfs.
#
# If a global git config already exists then the user is prompted to either
# create a new one (the old file is backed up, identity is preserved) or skip.
#
# The diff command shows the changes of the config against a fresh
# regeneration and the apply command syncs them back into this script by
# their key values: changed and new keys update or add their cfg line,
# removed keys lose it, tool gated keys go into their has_tool block and
# the identity stays out of the script. The patched script is verified to
# regenerate the config before it replaces this file.
#
# Usage: gitconfig.bash install|uninstall|list|diff|apply [--all]
#        gitconfig.bash regen <mirror>

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

gitconfig="${GIT_CONFIG_GLOBAL:-$HOME/.gitconfig}"

cfg () {
	git config --global "$@"
}

has_tool () {
	command -v "$1" > /dev/null 2>&1
}

# gen_gitconfig <user_name> <user_email>
gen_gitconfig () {
	local user_name="$1" user_email="$2"

	cfg core.editor vim

	# git-delta is nice for viewing diffs, skip it when not available.
	if has_tool delta; then
		cfg core.pager delta
		cfg interactive.diffFilter "delta --color-only"
		cfg delta.navigate true
	fi

	# Use git grep with custom colors and 'less' pager as a workaround for
	# git-delta pager changing '-' to ':' in some file names.
	cfg color.grep.filename magenta
	cfg color.grep.linenumber green

	cfg diff.tool vimdiff
	cfg diff.colorMoved default
	cfg merge.tool vimdiff
	cfg difftool.prompt false

	if has_tool git-lfs; then
		cfg filter.lfs.clean "git-lfs clean -- %f"
		cfg filter.lfs.smudge "git-lfs smudge -- %f"
		cfg filter.lfs.process "git-lfs filter-process"
		cfg filter.lfs.required true
	fi

	cfg pull.rebase true
	cfg init.defaultBranch main
	cfg user.useConfigOnly true

	cfg log.abbrevCommit false
	cfg log.decorate false

	if [ -n "$user_name" ]; then
		cfg user.name "$user_name"
	fi
	if [ -n "$user_email" ]; then
		cfg user.email "$user_email"
	fi
}

install_gitconfig () {
	local user_name="" user_email=""

	if [ -f "$gitconfig" ]; then
		if ! is_interactive; then
			# Not interactive so skip instead of overwriting.
			echo "Skip: $(tilde "$gitconfig") already exists."
			exit "$EXIT_SKIP"
		fi
		if ! prompt_yes_no \
			"$(tilde "$gitconfig") already exists, create a new one?"; then
			echo "Skip: keeping existing $(tilde "$gitconfig")."
			exit "$EXIT_SKIP"
		fi
		# Preserve identity from the existing config before it is replaced.
		user_name="$(git config --global user.name || true)"
		user_email="$(git config --global user.email || true)"
		backup_file "$gitconfig"
	fi

	# Identity presets, e.g. of a zenmoi reinstall that removed the
	# config file, used when the identity is not known from an existing
	# config.
	user_name="${user_name:-${ZENMOI_GIT_NAME:-}}"
	user_email="${user_email:-${ZENMOI_GIT_EMAIL:-}}"

	# Prompt for identity when it is not known.
	if [ -z "$user_name" ] || [ -z "$user_email" ]; then
		echo "Git identity is needed to generate $(tilde "$gitconfig")."
	fi
	if [ -z "$user_name" ]; then
		read -r -p "git user.name (empty to skip): " user_name || true
	fi
	if [ -z "$user_email" ]; then
		read -r -p "git user.email (empty to skip): " user_email || true
	fi

	gen_gitconfig "$user_name" "$user_email"
	echo "Generated $(tilde "$gitconfig")."
}

uninstall_gitconfig () {
	if [ ! -f "$gitconfig" ]; then
		exit "$EXIT_OK"
	fi

	# The git identity is machine specific, read it from the existing config
	# so that a config generated with the same identity is detected as
	# unmodified.
	local user_name="" user_email="" tmpconf=""
	user_name="$(git config --global user.name || true)"
	user_email="$(git config --global user.email || true)"

	tmpconf="$(mktemp)"
	rm -f "$tmpconf"

	(
		export GIT_CONFIG_GLOBAL="$tmpconf"
		gen_gitconfig "$user_name" "$user_email"
	)

	if cmp -s "$tmpconf" "$gitconfig"; then
		rm -f "$tmpconf"
		echo "Removed $(tilde "$gitconfig")."
		rm "$gitconfig"
		exit "$EXIT_OK"
	fi
	rm -f "$tmpconf"
	echo "Skip: keeping modified $(tilde "$gitconfig")."
	exit "$EXIT_SKIP"
}

# ini_keys prints the 'section.key<TAB>value' entries of a git config
# file, one per line and sorted, with the section and key names
# lowercased like git does. Subsections keep their case, bare keys read
# as true.
# Usage: ini_keys <file>
ini_keys () {
	awk '
		/^[ \t]*[#;]/ { next }
		/^[ \t]*$/ { next }
		{
			line = $0
			sub(/^[ \t]+/, "", line)
			if (substr(line, 1, 1) == "[") {
				sec = line
				sub(/\].*/, "", sec)
				sub(/^\[/, "", sec)
				rest = sec
				sec = ""
				if (match(rest, /^[^ \t"]+/)) {
					sec = tolower(substr(rest, RSTART, RLENGTH))
					rest = substr(rest, RLENGTH + 1)
				}
				sub(/^[ \t]+/, "", rest)
				if (substr(rest, 1, 1) == "\"") {
					sub(/^"/, "", rest)
					sub(/"$/, "", rest)
					sec = sec "." rest
				}
				next
			}
			eq = index(line, "=")
			if (eq > 0) {
				key = tolower(substr(line, 1, eq - 1))
				val = substr(line, eq + 1)
				sub(/[ \t]+$/, "", key)
				sub(/^[ \t]+/, "", val)
				if (substr(val, 1, 1) == "\"" && substr(val, length(val), 1) == "\"")
					val = substr(val, 2, length(val) - 2)
			} else {
				key = tolower(line)
				val = "true"
			}
			if (sec != "")
				print sec "." key "\t" val
		}
	' "$1" | sort
}

# regen_with regenerates the config with a script into the given fresh
# file, the identity of the existing config is piped to its prompts so
# the generated content matches this machine. The identity presets of
# the environment are unset so the piped identity wins.
# Usage: regen_with <script> <out file>
regen_with () {
	local script="$1" out="$2" name="" email=""

	if [ ! -f "$gitconfig" ]; then
		return 1
	fi
	name="$(git config --global user.name || true)"
	email="$(git config --global user.email || true)"
	rm -f "$out"
	printf '%s\n%s\n' "$name" "$email" | \
		env -u ZENMOI_GIT_NAME -u ZENMOI_GIT_EMAIL \
		GIT_CONFIG_GLOBAL="$out" bash "$script" install > /dev/null 2>&1
	[ -f "$out" ]
}

# regen_gitconfig regenerates the config into a mirror directory at its
# absolute destination path, the installer uses it to diff, hash and
# push the fresh content of its records.
# Usage: regen_gitconfig <mirror>
regen_gitconfig () {
	local out="$1$gitconfig"
	mkdir -p "$(dirname "$out")"
	regen_with "${BASH_SOURCE[0]}" "$out"
}

# regen_pristine regenerates the config into the given file as the
# pristine content this script would generate on this machine.
# Usage: regen_pristine <file>
regen_pristine () {
	regen_with "${BASH_SOURCE[0]}" "$1"
}

# diff_gitconfig shows the changes of the config against a fresh
# regeneration and exits 1 when they differ, like diff.
diff_gitconfig () {
	local tmp
	if [ ! -f "$gitconfig" ]; then
		echo "Missing: $(tilde "$gitconfig")."
		exit 1
	fi
	tmp="$(mktemp)"
	if ! regen_pristine "$tmp"; then
		echo "ERROR: could not regenerate $(tilde "$gitconfig")." >&2
		exit "$EXIT_ERROR"
	fi
	if cmp -s "$tmp" "$gitconfig"; then
		rm -f "$tmp"
		exit "$EXIT_OK"
	fi
	echo "diff generated $(tilde "$gitconfig")"
	diff -u -L "generated/$(tilde "$gitconfig")" -L "$(tilde "$gitconfig")" \
		"$tmp" "$gitconfig" || true
	rm -f "$tmp"
	exit 1
}

# apply_cfg_changes rewrites the cfg lines of this script: the keys of
# the set file get their new value, the keys of the remove file lose
# their cfg line and new keys are added to their has_tool block or to
# the unconditional part before the identity settings. Keys that find
# no place are reported on stderr.
# Usage: apply_cfg_changes <script> <set file> <remove file> <out file>
# The set file holds '<key>\t<value>' lines, the remove file keys.
apply_cfg_changes () {
	local script="$1" setfile="$2" delfile="$3" out="$4"
	awk -v SETFILE="$setfile" -v DELFILE="$delfile" '
		function quote(v) {
			if (v != "" && v ~ /^[A-Za-z0-9_.,:\/@%+=-]+$/)
				return v
			gsub(/\\/, "\\\\", v)
			gsub(/"/, "\\\\\"", v)
			return "\"" v "\""
		}
		BEGIN {
			while ((getline line < SETFILE) > 0) {
				pos = index(line, "\t")
				setval[substr(line, 1, pos - 1)] = substr(line, pos + 1)
				order[++nkeys] = substr(line, 1, pos - 1)
			}
			close(SETFILE)
			while ((getline line < DELFILE) > 0)
				delkey[line] = 1
			close(DELFILE)
		}
		{
			line = $0
			tail = line
			sub(/^[ \t]*/, "", tail)
			if (substr(tail, 1, 4) == "cfg ") {
				origkey = substr(tail, 5)
				sub(/[ \t].*$/, "", origkey)
				key = tolower(origkey)
				if (key in setval) {
					indent = line
					sub(/[^ \t].*$/, "", indent)
					print indent "cfg " origkey " " quote(setval[key])
					seen[key] = 1
					next
				}
				if (key in delkey) {
					seen[key] = 1
					next
				}
			}
			if (tail == "if has_tool delta; then")
				in_delta = 1
			if (tail == "if has_tool git-lfs; then")
				in_lfs = 1
			if (in_delta && tail == "fi") {
				for (i = 1; i <= nkeys; i++) {
					k = order[i]
					if (!(k in seen) && (k ~ /^delta\./ || k == "interactive.difffilter")) {
						print "\t\tcfg " k " " quote(setval[k])
						seen[k] = 1
					}
				}
				in_delta = 0
			}
			if (in_lfs && tail == "fi") {
				for (i = 1; i <= nkeys; i++) {
					k = order[i]
					if (!(k in seen) && k ~ /^filter\.lfs\./) {
						print "\t\tcfg " k " " quote(setval[k])
						seen[k] = 1
					}
				}
				in_lfs = 0
			}
			if (tail == "if [ -n \"$user_name\" ]; then") {
				for (i = 1; i <= nkeys; i++) {
					k = order[i]
					if (!(k in seen)) {
						print "\tcfg " k " " quote(setval[k])
						seen[k] = 1
					}
				}
			}
			print line
		}
		END {
			for (i = 1; i <= nkeys; i++)
				if (!(order[i] in seen))
					print "no place found for " order[i] > "/dev/stderr"
		}
	' "$script" > "$out"
}

# apply_gitconfig syncs the changes of the config back into this script
# by their key values. The patched script is verified to regenerate the
# config before it replaces this file.
# Usage: apply_gitconfig <apply all>
apply_gitconfig () {
	local all="$1"
	local d TAB=$'\t' tmp
	local script_dir
	script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

	if [ ! -f "$gitconfig" ]; then
		echo "Missing: $(tilde "$gitconfig")."
		exit "$EXIT_SKIP"
	fi
	tmp="$(mktemp)"
	if ! regen_pristine "$tmp"; then
		echo "ERROR: could not regenerate $(tilde "$gitconfig")." >&2
		exit "$EXIT_ERROR"
	fi

	d="$(mktemp -d)"
	ini_keys "$tmp" > "$d/base"
	ini_keys "$gitconfig" > "$d/live"
	rm -f "$tmp"
	cut -f1 "$d/base" > "$d/basekeys"
	cut -f1 "$d/live" > "$d/livekeys"
	: > "$d/set"
	: > "$d/del"
	# Changed keys with their live value.
	join -t "$TAB" "$d/base" "$d/live" | \
		awk -F '\t' '$2 != $3 { print $1 "\t" $3 }' >> "$d/set" || true
	# New keys with their live value.
	comm -13 "$d/basekeys" "$d/livekeys" | \
		join -t "$TAB" - "$d/live" >> "$d/set" || true
	# Removed keys.
	comm -23 "$d/basekeys" "$d/livekeys" > "$d/del"

	# The git identity is machine specific, it stays out of the script.
	if grep -qE '^user\.(name|email)\t' "$d/set" "$d/del"; then
		echo "The git identity is machine specific, it is not applied."
		grep -vE '^user\.(name|email)\t' "$d/set" > "$d/set.f" && \
			mv "$d/set.f" "$d/set"
		grep -vE '^user\.(name|email)\t' "$d/del" > "$d/del.f" && \
			mv "$d/del.f" "$d/del"
	fi

	if [ ! -s "$d/set" ] && [ ! -s "$d/del" ]; then
		echo "Only formatting of $(tilde "$gitconfig") changed, nothing to apply."
		rm -rf "$d"
		exit "$EXIT_OK"
	fi

	echo "Changes of $(tilde "$gitconfig") for scripts/config/gitconfig.bash:"
	awk -F '\t' '{ print "  " $1 " = " $2 }' "$d/set"
	sed 's/^/  - /' "$d/del"

	if [ "$all" -ne 1 ]; then
		if ! is_interactive; then
			echo "Skip: $(tilde "$gitconfig"), run with --all to apply without asking."
			rm -rf "$d"
			exit "$EXIT_SKIP"
		fi
		if ! prompt_yes_no "Apply these changes to scripts/config/gitconfig.bash?"; then
			echo "Skip: keeping scripts/config/gitconfig.bash."
			rm -rf "$d"
			exit "$EXIT_SKIP"
		fi
	fi

	# Patch a copy of this script next to a copy of common.bash so it
	# can run, verify it, then replace this file.
	local tmpdir ret=0 vtmp=""
	tmpdir="$(mktemp -d)"
	cp "$script_dir/gitconfig.bash" "$script_dir/common.bash" "$tmpdir/"
	apply_cfg_changes "$tmpdir/gitconfig.bash" "$d/set" "$d/del" \
		"$tmpdir/gitconfig.bash.new" 2> "$d/noplace" || ret=1
	if [ -s "$d/noplace" ]; then
		ret=1
	fi
	if [ "$ret" -eq 0 ]; then
		# Verify that the patched script regenerates the config with
		# the keys of the live one.
		vtmp="$(mktemp)"
		if ! regen_with "$tmpdir/gitconfig.bash.new" "$vtmp" || \
			! cmp -s <(ini_keys "$vtmp") <(ini_keys "$gitconfig"); then
			ret=1
		fi
	fi
	if [ "$ret" -ne 0 ]; then
		echo "Skip: the patched scripts/config/gitconfig.bash does not" \
			"reproduce $(tilde "$gitconfig"), apply its changes manually."
		rm -f "$vtmp" "$vtmp.bak."*
		rm -rf "$d" "$tmpdir"
		exit "$EXIT_SKIP"
	fi
	mv "$tmpdir/gitconfig.bash.new" "$script_dir/gitconfig.bash"
	echo "Applied the changes of $(tilde "$gitconfig") to" \
		"scripts/config/gitconfig.bash."
	rm -f "$vtmp" "$vtmp.bak."*
	rm -rf "$d" "$tmpdir"
	exit "$EXIT_OK"
}

main () {
	case "${1:-}" in
	install)
		install_gitconfig
		;;
	uninstall)
		uninstall_gitconfig
		;;
	list)
		echo "$gitconfig"
		;;
	regen)
		shift
		if [ $# -ne 1 ]; then
			gen_usage gitconfig.bash
			exit "$EXIT_ERROR"
		fi
		regen_gitconfig "$1"
		;;
	diff)
		diff_gitconfig
		;;
	apply)
		shift
		local all=0
		if [ "${1:-}" = "--all" ]; then
			all=1
		fi
		apply_gitconfig "$all"
		;;
	*)
		gen_usage gitconfig.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
