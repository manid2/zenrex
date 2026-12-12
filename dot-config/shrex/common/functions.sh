# shellcheck shell=bash
# shellcheck disable=SC1090
find_plugins () {
	local pdir=~/.config/"$1"/plugins/
	find "$pdir" -maxdepth 1 -not -path "$pdir" -type d \
	     -printf "%p\n" 2>/dev/null | sort
}

source_plugins () {
	local shell="$1"
	local psfx="${shell}"
	local pdir="${shell}rex"
	# NOTE: keep the declarations out of the loop and with a value, a
	# bare 'local name' prints an already set variable in zsh.
	local ppath="" pname="" pfile=""

	if [ "$shell" = "sh" ]; then
		pdir="shrex"
	fi

	while IFS= read -r ppath;
	do
		pname="$(basename "$ppath")"
		pfile="$ppath/$pname.plugin.$psfx"

		if [ -f "$pfile" ]; then
			source "$pfile"
		fi
	done < <(find_plugins "$pdir")
}
