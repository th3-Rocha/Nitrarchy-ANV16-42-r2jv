#!/usr/bin/env bash
# Installs the NitroSense key listener for the current user (no root).
# Reading the key also needs the udev rule, which is installed once with sudo:
#   sudo install -m 644 integrations/keys/60-nitrarchy-keys.rules /etc/udev/rules.d/
#   sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=hidraw
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../integrations/keys" && pwd)"
install -Dm644 "$source_dir/nitro-keys.py" "$HOME/.local/share/nitrarchy/nitro-keys.py"
install -Dm644 "$source_dir/nitrarchy-keys.service" "$HOME/.config/systemd/user/nitrarchy-keys.service"
systemctl --user daemon-reload
systemctl --user enable nitrarchy-keys.service
systemctl --user restart nitrarchy-keys.service
