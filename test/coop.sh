#!/bin/sh
# One part of test_coop.gd, with several games at once: climb, fight, join, down, kinds, wings, faces, bang, chiefs, shows, walls, haunted, grip, owed, reach, brings, over, flown, hoisted, leftovers, heirs, fallen, hangs, tides, called, bells, late, amid, amid2, unfound, raised, hosts or alone. scripts/test.sh runs this in the container.
part=$1
case $part in fight) many=3 ;; alone) many=1 ;; *) many=2 ;; esac
port=$((20000 + $$ % 10000))
dir=$(mktemp -d)
i=0
while [ $i -lt $many ]; do
	timeout -k 20 -s SEGV 300 "${GODOT:-godot}" --headless --max-fps 60 --script test/test_coop.gd -- $port $i $many $part "$dir" > "$dir/out.$i" 2>&1 &
	pids="$pids $!"
	i=$((i + 1))
done
status=0
for p in $pids; do wait $p || status=1; done
cat "$dir"/out.*
exit $status
