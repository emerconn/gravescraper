#!/bin/sh
# Run every check at once. Needs Docker and Node 22+. SUITES="rules guns" runs only the suites named.
cd "$(dirname "$0")/.."
# Docker has little memory, and several agents test at once: with too many games in Docker some games are killed. And each game takes a whole core, on the
# computer the user plays on. So the games wait for room. GAMES=12 when nobody else is there.
room() {
	[ "$GODOT" ] && return
	while [ "$(docker ps -q --filter ancestor=godot-arm | wc -l)" -ge "${GAMES:-5}" ]; do sleep $((1 + $$ % 3)); done
}
# In the container, on a copy of the project: through the folder the container shares with the Mac everything takes three times as long.
inside() {
	how="$1 $2"; shift 2
	docker run --rm --init $how -v "$PWD":/game:ro --entrypoint sh godot-arm -c 'mkdir /tmp/g && cp -r game test project.godot export_presets.cfg /tmp/g && cd /tmp/g && exec "$@"' sh "$@"
}
suite() {
	if [ "$1" = notes ]; then
		node test/check_notes.mjs && node test/check_words.mjs
	elif [ "$1" = unused ]; then
		if [ "$GODOT" ]; then test/unused.sh; else inside --cpu-shares 1024 test/unused.sh; fi
	elif [ "$1" = climb ] || [ "$1" = fight ] || [ "$1" = join ] || [ "$1" = down ] || [ "$1" = kinds ] || [ "$1" = wings ] || [ "$1" = faces ] || [ "$1" = alone ] || [ "$1" = shows ] || [ "$1" = bang ] || [ "$1" = chiefs ] || [ "$1" = walls ] || [ "$1" = hangs ] || [ "$1" = haunted ] || [ "$1" = grip ] || [ "$1" = owed ] || [ "$1" = reach ] || [ "$1" = brings ] || [ "$1" = over ] || [ "$1" = hoisted ] || [ "$1" = leftovers ] || [ "$1" = heirs ] || [ "$1" = fallen ] || [ "$1" = tides ] || [ "$1" = called ] || [ "$1" = lifts ] || [ "$1" = bells ] || [ "$1" = late ] || [ "$1" = amid ] || [ "$1" = amid2 ] || [ "$1" = unfound ] || [ "$1" = raised ] || [ "$1" = hosts ]; then # several games together
		if [ "$GODOT" ]; then test/coop.sh "$1"; else inside --cpu-shares 8192 test/coop.sh "$1"; fi # co-op suites run in real time, so co-op goes before the rest
	else
		case $1 in ram|hurler|climber|wheel) from=test/test_bosses.gd ;; pieces|past|dark) from=test/test_mason.gd ;; hand|hand2) from=test/test_hand.gd ;; carry) from=test/test_carriers.gd ;; bulk) from=test/test_bulk.gd ;; hook) from=test/test_hook.gd ;; box) from=test/test_box.gd ;; holes) from=test/test_holes.gd ;; blaze) from=test/test_blaze.gd ;; horde) from=test/test_horde.gd ;; tower) from=test/test_tower.gd ;; arm) from=test/test_arm.gd ;; staff) from=test/test_staff.gd ;; ledge|ledge2) from=test/test_edge.gd ;; dying|dying2) from=test/test_last.gd ;; flight) from=test/test_flight.gd ;; rest|heap|fights|hunts|hunts2) from=test/test_heap.gd ;; rush|lies|ends|bell|turns) from=test/test_rush.gd ;; starts) from=test/test_start.gd ;; threads) from=test/test_threads.gd ;; lost) from=test/test_lost.gd ;; chaos|seams) from=test/test_chaos.gd ;; signs) from=test/test_signs.gd ;; ring|down1|down2|down3|real|trouble|again) from=test/test_waydown.gd ;; *) from=test/test_fps.gd ;; esac
		if [ "$GODOT" ]; then # as in build.sh
			timeout 300 $GODOT --headless --fixed-fps 60 --script $from -- "$1"
		else
			inside --cpu-shares 1024 timeout 900 godot --headless --fixed-fps 60 --script $from -- "$1"
		fi
		code=$? # a suite hung on GitHub once, and after 15 minutes nobody knew which suite (2026-12-28)
		[ $code = 124 ] && echo "FAIL $1 hangs: no end after 300 seconds (900 in Docker)"
		return $code
	fi
}
[ "$SUITES" ] || SUITES="notes unused rules holes blaze horde bulk signs threads chaos seams high inside rig rig2 goals rush lies ends bell turns starts hoist edge debt bot floors guns aims noises gore wares hand hand2 arm staff carry box ledge ledge2 hook dying dying2 ram hurler climber wheel rest heap fights hunts hunts2 fits fliers drones bow kaboom topple mech pieces past dark tower flight climb fight join down kinds wings faces alone bang chiefs shows walls haunted grip owed reach brings over hoisted leftovers heirs fallen hangs tides called lifts ring down1 down2 down3 real trouble again bells late amid amid2 unfound raised hosts lost"
# Zombies are random, so once in a while a test fails by chance. Only what fails twice in a row counts.
run() {
	from=$(date +%s)
	for try in 1 2; do
		[ "$1" = notes ] || room
		said=$(suite "$1" 2>&1) && ok=0 || ok=1
		case "$said" in *"SCRIPT ERROR"*) ok=1; break ;; esac # the tests go on after one, but the app may crash
		[ $ok = 0 ] && break
		[ $try = 1 ] && echo "$said" | awk -v s="$1" '/^FAIL /{sub(/^FAIL /, "ONCE, so " s " runs again: "); print; f=1; next} f && /^ /{print; next} {f=0}' # with the lines below that say more
	done
	echo "$said" | awk '!/^SCRIPT ERROR|^ +at: / || !seen[$0]++' # each error once
	echo "TOOK $1 $(($(date +%s) - from)) s"
	return $ok
}
for s in $SUITES; do
	while [ ! "$GODOT" ] && [ "$(jobs -r | wc -l)" -ge 12 ]; do sleep 0.5; done # one Docker hears of too late would be one too many
	run "$s" & pids="$pids $!"
done
status=0
for p in $pids; do wait "$p" || status=1; done
[ $status = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $status
