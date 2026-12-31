# shellcheck shell=bash disable=SC1090,SC2034,SC2059
# zsh prompt file, to be sourced into ~/.zshrc

# zsh/datetime module provides EPOCHREALTIME
zmodload zsh/datetime 2>/dev/null || true

# Variable to identify the chroot for display in prompt
if [[ -z "${debian_chroot:-}" ]] && [[ -r /etc/debian_chroot ]]; then
	debian_chroot=$(cat /etc/debian_chroot)
fi

# override default virtualenv indicator in prompt
VIRTUAL_ENV_DISABLE_PROMPT=1

_venv_name() {
        local env_var="$1"
        local env_value="${(P)env_var}"
        if [[ -n "$env_value" ]]; then
                echo "($(basename "${env_value}"))$uc_bdl_h"
        fi
}

venv_info () {
	local venv_vars=(
		CONDA_DEFAULT_ENV
		VIRTUAL_ENV
	)

	local _val
	for env_var in "${venv_vars[@]}"; do
		_val=$(_venv_name "$env_var")
		if [[ -n "$_val" ]]; then
			echo "$_val"
			return 0
		fi
	done
}

# Format elapsed time of the last command into a human readable string.
# Sets _gps1_time_str (empty when nothing was timed) and clears _gps1_timer.
_gps1_cmd_time () {
	_gps1_time_str=""
	[[ -n "$_gps1_timer" ]] || return 0

	# EPOCHREALTIME is seconds.fraction (~1.8e9). Subtracting the
	# dot-stripped values as integers overflows 64-bit zsh arithmetic,
	# so compute the delta in seconds + microseconds parts instead.
	# The fraction prints with full double precision, e.g. 10 digits on
	# macOS and 6 on Linux, so normalize it to exactly 6 microsecond
	# digits before subtracting; more digits would count as microseconds
	# and inflate the sub-second part of the delta 10000-fold.
	local _gps1_now=$EPOCHREALTIME
	local _gps1_now_s=${_gps1_now%%.*}
	local _gps1_now_f=${_gps1_now#*.}
	[[ "$_gps1_now_f" == "$_gps1_now" ]] && _gps1_now_f=0
	local _gps1_now_us=${${(r:6::0:)_gps1_now_f}[1,6]}
	local _gps1_timer_s=${_gps1_timer%%.*}
	local _gps1_timer_f=${_gps1_timer#*.}
	[[ "$_gps1_timer_f" == "$_gps1_timer" ]] && _gps1_timer_f=0
	local _gps1_timer_us=${${(r:6::0:)_gps1_timer_f}[1,6]}

	local _gps1_us=$(( (_gps1_now_s - _gps1_timer_s) * 1000000 + _gps1_now_us - _gps1_timer_us ))
	if (( _gps1_us < 1000000 )); then
		# less than a second -> milliseconds
		_gps1_time_str="$(( _gps1_us / 1000 ))ms"
	elif (( _gps1_us < 60000000 )); then
		# less than a minute -> seconds (one decimal)
		local _gps1_s=$(( _gps1_us / 1000000 ))
		local _gps1_rem=$(( (_gps1_us % 1000000) / 100000 ))
		if (( _gps1_rem > 0 )); then
			_gps1_time_str="${_gps1_s}.${_gps1_rem}s"
		else
			_gps1_time_str="${_gps1_s}s"
		fi
	elif (( _gps1_us < 3600000000 )); then
		# less than an hour -> minutes:seconds
		local _gps1_s=$(( _gps1_us / 1000000 ))
		_gps1_time_str="$(( _gps1_s / 60 ))m $(( _gps1_s % 60 ))s"
	else
		# hours:minutes:seconds
		local _gps1_s=$(( _gps1_us / 1000000 ))
		_gps1_time_str="$(( _gps1_s / 3600 ))h $(( (_gps1_s % 3600) / 60 ))m $(( _gps1_s % 60 ))s"
	fi
	_gps1_timer=""
}

# set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
	xterm-color | *-256color) color_prompt=yes ;;
esac

# uncomment for a colored prompt, if the terminal has the capability; turned
# off by default to not distract the user: the focus in a terminal window
# should be on the output of commands, not on the prompt
force_color_prompt=yes

if [[ -n "$force_color_prompt" ]]; then
	if [[ -x /usr/bin/tput ]] && tput setaf 1 >&/dev/null; then
		# We have color support; assume it's compliant with Ecma-48
		# (ISO/IEC-6429). (Lack of such support is extremely rare, and such
		# a case would tend to support setf rather than setaf.)
		color_prompt=yes
	else
		color_prompt=
	fi
fi

_gps1_pre=''
_gps1_str=''
_gps1_post=''

if [[ "$color_prompt" == yes ]]; then
	# set color prompt
	# normal user color and symbol
	_user_sym='$'
	_user_color='%F{green}'
	# root user color and symbol
	if [[ "$EUID" -eq 0 ]]; then
		_user_sym='#'
		_user_color='%F{magenta}'
	fi

	# initialize PROMPT
	PROMPT=''
	# box start ┌──
	PROMPT+=$'$_user_color$uc_bdl_dr$uc_bdl_h$uc_bdl_h'

	# add chroot if available
	PROMPT+=$'${debian_chroot:+($debian_chroot)$uc_bdl_h}'

	# add venv if available
	PROMPT+=$'$(venv_info)'

	# (user@host:cwd)
	PROMPT+=$'(%F{cyan}%n%f%F{yellow}@%f%F{cyan}%m%f%F{yellow}:%f'
	PROMPT+=$'%F{blue}%16<..<%~%<<%f$_user_color)$uc_bdl_h'

	# [date time] in dd-Mon-yyyy H:M:S.ms in 24 hr format
	PROMPT+=$'(%F{magenta}%D{%d-%b-%Y %H:%M:%S.%.}%f$_user_color)$uc_bdl_h'

	_gps1_pre+=$PROMPT

	# add user prompt symbol '$' or '#' if root
	_gps1_post+=$'\n$uc_bdl_ur$uc_bdl_h%B%F{blue}$_user_sym%b%F{reset} '
	PROMPT+="$_gps1_post"
else
	# set colorless prompt
	PROMPT='${debian_chroot:+($debian_chroot)}%n@%m:%~%# '
fi

# If this is an xterm set the title to user@host:dir
case "$TERM" in
	xterm* | rxvt*)
		TERM_TITLE=$'\e]0;${debian_chroot:+($debian_chroot)}%n@%m: %1~\a'
		;;
	*) ;;
esac

new_line_before_prompt=yes

# Record the start time (seconds.microseconds since epoch) when a command begins.
preexec() {
	_gps1_timer=$EPOCHREALTIME
}

precmd () {
	# Print the previously configured title
	print -Pnr -- "$TERM_TITLE"

	# Print a new line before the prompt, but only if it is not the first
	# line
	if [[ "$new_line_before_prompt" == yes ]]; then
		if [[ -z "$_NEW_LINE_BEFORE_PROMPT" ]]; then
			_NEW_LINE_BEFORE_PROMPT=1
		else
			print ""
		fi
	fi

	PROMPT="$_gps1_pre"

	# command exit code
	PROMPT+=$'(%(?.%F{green}%?%f.%F{red}%?%f)$_user_color)'

	# time taken for the last command
	_gps1_cmd_time
	if [[ -n "$_gps1_time_str" ]]; then
		PROMPT+=$'$uc_bdl_h(%F{yellow}${_gps1_time_str}%f$_user_color)'
	fi

	# add git status prompt
	if [[ $(command -v __git_ps1) ]]; then
		_gps1_str="$(__git_ps1 '%s')"
		_gps1_sha="$(git_short_sha)"
		if [[ -n "${_gps1_str// -}" ]]; then
			PROMPT+="$uc_bdl_h("
			PROMPT+=$'%24<..<$_gps1_str%<<'
			PROMPT+=" %F{cyan}"
			PROMPT+=$'%8<..<$_gps1_sha%<<'
			PROMPT+="$_user_color)"
		fi
	fi

	PROMPT+="$_gps1_post"
}
