# shellcheck disable=SC1090
# add user local bin path to PATH
export PATH="$HOME/.local/bin:$PATH"

# Source local scripts from ~/.bashrc.d/
for _f in "$HOME"/.bashrc.d/*.bash; do
    [ -f "$_f" ] && . "$_f"
done
unset _f
