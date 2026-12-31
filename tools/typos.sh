#!/bin/bash
# tools/typos.sh <godot> : finds calls to functions that do not exist on one of the game's own classes. Godot only
# warns about these, and by default does not even do that. Works on a throwaway copy.
T=$(mktemp -d); tar cf - --exclude=.git --exclude=build --exclude=assets . | tar xf - -C "$T"; ln -s "$PWD/assets" "$T/assets"
printf '\n[debug]\n\ngdscript/warnings/unsafe_method_access=2\ngdscript/warnings/unsafe_property_access=2\n' >> "$T/project.godot"
cat > "$T/w.gd" <<'G'
extends SceneTree
func _initialize():
	var todo := ["res://src", "res://tests"]
	while todo:
		var d: String = todo.pop_back()
		for x in DirAccess.get_directories_at(d): todo.append(d + "/" + x)
		for f in DirAccess.get_files_at(d): if f.ends_with(".gd"): load(d + "/" + f)
	quit()
G
out=$(timeout 100 "$1" --headless --path "$T" --script w.gd 2>&1 | grep -A1 "not present on" | grep -v "^--" | paste - - | grep -v 'type "\(Variant\|InputEvent\|Node\|Object\)"')
rm -rf "$T"; [ -z "$out" ] && echo "no misspelled calls" || { echo "$out"; exit 1; }
