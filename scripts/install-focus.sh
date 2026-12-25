#!/usr/bin/env bash
# Copies the Game Focus icon into the Omarchy plugins folder.
# To put it on the bar: omarchy bar put rocha.focus --section right
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../integrations/omarchy-focus" && pwd)"
target="$HOME/.config/omarchy/plugins/rocha.focus"
state="${XDG_STATE_HOME:-$HOME/.local/state}/nitrarchy/focus"

omarchy plugin validate "$source_dir"
mkdir -p "$target" "${state%/*}"
# The bar can only watch a file that already exists.
[[ -e $state ]] || : >"$state"
cp "$source_dir"/* "$target"/
