#!/usr/bin/env bash
# Copies the panel into the Omarchy plugins folder.
# A symlink does not work: the shell refuses to validate it.
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../integrations/omarchy-plugin" && pwd)"
target="$HOME/.config/omarchy/plugins/rocha.nitrarchy"

omarchy plugin validate "$source_dir"
[[ -L $target ]] && rm "$target"
mkdir -p "$target"
cp -r "$source_dir"/* "$target"/
echo "Panel installed. The shell keeps old QML in memory, so run: omarchy restart shell"
