#!/bin/sh
# One part of test_coop.gd, with several games at once: climb, fight, join, down, kinds, rides, wings, faces, bang, chiefs, shows, walls, haunted, grip, owed, reach, brings, over, flown, hoisted, plunge, plunge2, crushed to crushed5, leftovers, heirs, fallen, hangs, tides, called, bells, storm, gathers, parts, deserted, picks, restless, latecomer, late, amid, amid2, amid3, amid4, unfound, raised, eaten, bridges, roped, hosts or alone. scripts/test.sh runs this in the container.
part=$1
case $part in fight | gathers | parts | storm | latecomer | roped) many=3 ;; restless) many=4 ;; alone) many=1 ;; *) many=2 ;; esac
port=$((20000 + $$ % 10000))
dir=$(mktemp -d)
i=0
while [ $i -lt $many ]; do
	timeout --foreground -k 20 -s SEGV 300 "${GODOT:-godot}" --headless --max-fps 60 --script test/test_coop.gd -- $port $i $many $part "$dir" > "$dir/out.$i" 2>&1 &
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
