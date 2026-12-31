# shellcheck shell=bash
# Bash options file, to be sourced into ~/.bashrc

# Control bash history
HISTCONTROL=ignoreboth # ignore duplicates and commands with leading space
HISTSIZE=1000          # no. of cmds stored in memory in current session
HISTFILESIZE=2000      # no. of cmds at startup + no. of cmds at session end
shopt -s histappend    # append to previous history

# Check window size after each command, updates LINES & COLUMNS if needed
shopt -s checkwinsize
