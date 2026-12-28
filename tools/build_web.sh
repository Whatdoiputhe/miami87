#!/usr/bin/env bash
# Test the project, then export the browser build to build/web/.
# Needs Godot 4.8 and its export templates; set GODOT to the editor binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web && touch build/.gdignore
"$GODOT" --headless --path . --import
"$GODOT" --headless --fixed-fps 60 --path . --script tests/smoke.gd
"$GODOT" --headless --path . --export-release Web build/web/index.html
test -s build/web/index.wasm && test -s build/web/index.pck
# The private test page refuses .pck files; web/shell.html loads this text copy instead.
base64 -w0 build/web/index.pck > build/web/index.pck.txt
rm build/web/index.pck
ls -l build/web
