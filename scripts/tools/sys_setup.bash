#!/bin/bash

# Setup system executables from bins/. Run as root to install them into
# /usr/local/bin, without root they are installed into ~/.local/bin.

set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/common.bash"

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

for src in "$repo"/bins/*; do
	[ -f "$src" ] || continue
	install_bin "$src"
done
