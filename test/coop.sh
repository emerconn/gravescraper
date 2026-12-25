#!/bin/sh
# One part of test_coop.gd, with several games at once: climb, fight, join, down, kinds, wings or faces. ./test.sh runs this in the container.
part=$1
[ "$part" = fight ] && many=3 || many=2
port=$((20000 + $$ % 10000))
dir=$(mktemp -d)
i=0
while [ $i -lt $many ]; do
	timeout 110 "${GODOT:-godot}" --headless --max-fps 60 --script test/test_coop.gd -- $port $i $many $part "$dir" > "$dir/out.$i" 2>&1 &
	pids="$pids $!"
	i=$((i + 1))
done
status=0
for p in $pids; do wait $p || status=1; done
cat "$dir"/out.*
exit $status
