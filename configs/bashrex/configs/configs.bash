# shellcheck shell=bash
# Bash configs file, to be sourced into ~/.bashrc

# Make less more friendly for non-text input files, see lesspipe(1)
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"
