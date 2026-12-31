#!/bin/sh
# One suite of the test_coop scripts, with several games at once: aboard, souls, collects, climb, fight, join, down, kinds, rides, bombed, wings, faces, bang, chiefs, shows, walls, mouths, apart, haunted, grip, owed, reach, brings, over, flown, hoisted, plunge, plunge2, crushed to crushed5, leftovers, heirs, fallen, hangs, tides, called, bells, storm, gathers, parts, deserted, picks, restless, latecomer, late, amid, amid2, amid3, amid4, unfound, raised, eaten, bridges, giants, tinies, studio, roped, dolls, hands, winged, stalls, talks, hollers, overheard, loose, hosts or alone. scripts/test.sh runs this in the container.
part=$1
case $part in fight | gathers | parts | storm | latecomer | roped | stalls | talks) many=3 ;; restless) many=4 ;; alone) many=1 ;; *) many=2 ;; esac
script=$(grep -l "^func $part()" test/test_coop*.gd | head -1)
port=$((20000 + $$ % 10000))
dir=$(mktemp -d)
i=0
while [ $i -lt $many ]; do
	timeout --foreground -k 20 -s SEGV 300 "${GODOT:-godot}" --headless --max-fps 60 --script "$script" -- $port $i $many $part "$dir" > "$dir/out.$i" 2>&1 &
	pids="$pids $!"
	i=$((i + 1))
done
status=0
i=0
for p in $pids; do
	wait $p; code=$?
	[ $code = 0 ] || status=1
	case $code in 124 | 137) echo "FAIL player $((i + 1)) hangs: no end after 300 seconds" >> "$dir/out.$i" ;; esac
	i=$((i + 1))
done
cat "$dir"/out.*
exit $status
