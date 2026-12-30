#!/bin/sh
# Every name in the game is needed. Godot's own warnings about unused variables, parameters and signals and about lines that are never reached count as
# errors here, and so do changes that only hit a copy (a small function that sets a variable of the function around). A constant or variable that is written down
# once and never named again fails too. An unused parameter that has to be there gets a _ in front.
dir=$(mktemp -d) && cp -r game test project.godot "$dir" && cd "$dir" || exit 1
printf '\n[debug]\n\n' >> project.godot
for w in unused_variable unused_local_constant unused_private_class_variable unused_parameter unused_signal unreachable_code unreachable_pattern standalone_expression confusable_capture_reassignment confusable_temporary_modification; do
	echo "gdscript/warnings/$w=2" >> project.godot
done
printf 'extends SceneTree\nfunc _initialize() -> void:\n\tfor f in DirAccess.get_files_at("res://game"):\n\t\tif f.ends_with(".gd"):\n\t\t\tload("res://game/" + f)\n\tquit()\n' > all.gd
# a script with an error can hide the errors in the scripts that need that script, so run the suite again after mending
found=$("${GODOT:-godot}" --headless --script all.gd 2>&1 | grep -A1 "Parse Error" | sed -n 's/ (Warning treated as error.)//; s/.*Parse Error: //p; s/.*res:\/\/\(.*\))/     \1/p')
cat game/*.gd test/*.gd | grep -oE '\w+' | sort | uniq -c | awk '$1 == 1 {print $2}' > names
once=$(grep -HoE '^	*(static )?(const|var) \w+' game/*.gd | awk 'NR == FNR {one[$1] = 1; next} $NF in one {sub(/:.*/, "", $1); print $1 " never uses " $NF}' names -)
# a name that stands twice in the same match: the second line never runs. Godot doesn't say so
twice=$(awk '{ match($0, /^\t*/); d = RLENGTH; line = substr($0, d + 1) }
	line ~ /^match .*:/ { turn[d + 1]++ }
	line ~ /^"[^"]*"(, "[^"]*")*:/ { sub(/":.*/, "\"", line); n = split(line, all, ", ")
		for (i = 1; i <= n; i++) if (seen[FILENAME, d, turn[d], all[i]]++) print FILENAME ":" FNR " has " all[i] " twice in a match" }' game/*.gd)
if [ "$found$once$twice" ]; then
	echo "FAIL unused names:"
	printf '%s\n%s\n%s\n' "$found" "$once" "$twice" | sed '/^$/d; s/^/     /'
	exit 1
fi
echo "PASS every name in the game is used"
