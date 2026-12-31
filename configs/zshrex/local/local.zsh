# shellcheck shell=bash disable=SC1090
# add user local bin path
path=($HOME/.local/bin $path)

# Source local scripts from ~/.zshrc.d/
for _f in "$HOME"/.zshrc.d/*.zsh; do
    [ -f "$_f" ] && . "$_f"
done
unset _f
