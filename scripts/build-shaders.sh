#!/usr/bin/env bash
# Compiles the panel's shaders. Only needed after editing a .frag file.
# qsb comes with the qt6-shadertools package; QSB can point to another copy.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../integrations/omarchy-plugin"
for shader in *.frag; do
  "${QSB:-/usr/lib/qt6/bin/qsb}" --glsl "100 es,120,150,300 es" -o "$shader.qsb" "$shader"
done
