#!/usr/bin/env bash
# Game focus: keeps one monitor on and turns every other one off, laptop screen included.
# Usage: focus.sh toggle <monitor> | on <monitor> | off
#
# "On" is a Lua flag in Omarchy's toggles folder, so it survives config reloads.
# It names the Hyprland session that made it, so it does nothing after a reboot.
set -euo pipefail

state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
flag="$state_home/omarchy/toggles/hypr/nitrarchy-focus.lua"
state="$state_home/nitrarchy/focus" # "<session>\t<monitor>", empty when off; the bar icon reads it
session="${HYPRLAND_INSTANCE_SIGNATURE:?Hyprland is not running}"
self="$(readlink -f "${BASH_SOURCE[0]}")"

mkdir -p "${flag%/*}" "${state%/*}"
exec 9>"$state.lock"
flock 9

is_name() { [[ $1 =~ ^[A-Za-z0-9._-]+$ ]]; }

is_on() { [[ -f $flag && "$(cut -f1 "$state" 2>/dev/null)" == "$session" ]]; }

turn_off() {
  rm -f "$flag"
  : >"$state"
  hyprctl reload >/dev/null
}

turn_on() {
  local keep="$1" monitors name others=() enabled=""
  is_name "$keep" || { echo "Invalid monitor name" >&2; exit 1; }
  monitors=$(hyprctl monitors all -j)
  jq -e --arg keep "$keep" 'any(.[]; .name == $keep and .disabled == false)' <<<"$monitors" >/dev/null \
    || { echo "$keep is not on" >&2; exit 1; }

  while read -r name; do
    is_name "$name" && others+=("$name")
  done < <(jq -r --arg keep "$keep" '.[].name | select(. != $keep and . != "FALLBACK")' <<<"$monitors")
  ((${#others[@]})) || { echo "No other monitor to turn off" >&2; exit 1; }

  {
    printf 'if os.getenv("HYPRLAND_INSTANCE_SIGNATURE") == "%s" then\n' "$session"
    printf '  hl.monitor({ output = "%s", disabled = true })\n' "${others[@]}"
    # Losing the only monitor left on must never leave every screen dark.
    printf '  hl.on("monitor.removed", function(monitor)\n'
    printf '    if monitor and monitor.name == "%s" then\n' "$keep"
    printf '      hl.timer(function() hl.exec_cmd([==[%q off]==]) end, { type = "oneshot", timeout = 50 })\n' "$self"
    printf '    end\n  end)\nend\n'
  } >"$flag.tmp"
  mv "$flag.tmp" "$flag"
  printf '%s\t%s\n' "$session" "$keep" >"$state"
  hyprctl reload >/dev/null

  for _ in 1 2 3 4 5 6; do
    sleep 0.5
    enabled=$(hyprctl monitors -j | jq -r --arg keep "$keep" 'any(.[]; .name == $keep)') || enabled=""
    [[ $enabled == true ]] && return 0
  done
  turn_off
  echo "$keep did not stay on, so every monitor was brought back" >&2
  exit 1
}

case "${1:-}" in
  toggle) if is_on; then turn_off; else turn_on "${2:-}"; fi ;;
  on) turn_on "${2:-}" ;;
  off) turn_off ;;
  *) echo "Usage: ${0##*/} toggle <monitor> | on <monitor> | off" >&2; exit 1 ;;
esac
