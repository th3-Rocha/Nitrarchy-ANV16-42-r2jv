#!/usr/bin/env bash
# Copies the panel into the Omarchy plugins folder, where the shell reloads it.
# A symlink doesn't work: the shell neither validates it nor notices edits.
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../integrations/omarchy-plugin" && pwd)"
target="$HOME/.config/omarchy/plugins/rocha.nitrarchy"

omarchy plugin validate "$source_dir"
[[ -L $target ]] && rm "$target"
mkdir -p "$target"
cp "$source_dir"/* "$target"/
echo "Panel installed. First time: omarchy plugin enable rocha.nitrarchy right"
