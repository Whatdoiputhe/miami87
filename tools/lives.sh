#!/bin/bash
# tools/lives.sh out.txt lives-of-each-kind processes : hundreds of three-year lives, then a summary.
G=${GODOT:-godot}; OUT=$1; N=${2:-60}; P=${3:-2}; cd "$(dirname "$0")/.."; : > "$OUT"
for i in $(seq 0 $((N / 3 - 1))); do for k in harmless careful patient careless; do echo "$k $((1000 + i * 3)) 3 1095"; done; done |
	xargs -P "$P" -L 1 sh -c 'timeout 1500 '"$G"' --headless --path . --script tests/lives.gd -- "$@" 2>&1 | grep "^LIFE\|SCRIPT ERROR" >> '"$OUT" _
python3 -I tools/lives.py "$OUT"
