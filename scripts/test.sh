#!/bin/sh
# Runs suites, all at once: SUITES="rules guns" scripts/test.sh. Without SUITES every suite in test/suites.txt. Needs Docker and Node 22+, or on Linux GODOT=<Godot> instead of Docker.
cd "$(dirname "$0")/.."
all=$(sed -n '/^#/d; s/^.*: //p' test/suites.txt | tr ' ' '\n') # script:suite
[ "$SUITES" ] || SUITES=$(echo "$all" | sed 's/.*://')
for s in $SUITES; do echo "$all" | grep -q ":$s\$" || { echo "There is no suite $s. All suites are in test/suites.txt."; exit 1; }; done
[ "$GODOT" ] && LONG=420 || LONG=900 # seconds: a suite hung on GitHub once, and after 15 minutes nobody knew which suite (2026-12-28). With 300 long suites ended too early on a busy machine (2026-12-31)

# Docker has little memory, and several agents test at once: with too many games in Docker some games are killed. And each game takes a whole core, on the
# computer the user plays on. So the games wait for room. GAMES=12 when nobody else is there.
room() {
	[ "$GODOT" ] && return
	while [ "$(docker ps -q --filter ancestor=godot-arm | wc -l)" -ge "${GAMES:-5}" ]; do sleep $((1 + $$ % 3)); done
}
# In Docker, on a copy of the project: through the folder the container shares with the Mac everything takes three times as long. The first word is how much of
# the processor the game gets when others want the processor too.
game() {
	share=$1; shift
	[ "$GODOT" ] && { "$@"; return; }
	docker run --rm --init --cpu-shares "$share" -v "$PWD":/game:ro --entrypoint sh godot-arm -c 'mkdir /tmp/g && cp -r game test project.godot export_presets.cfg /tmp/g && cd /tmp/g && exec "$@"' sh "$@"
}
# SEGV: a game that hangs then says in which line the game hangs, as in a crash. Without --foreground the signal comes twice, and the second signal often ends the game before a word is said.
suite() {
	from=$(echo "$all" | sed -n "s/:$1\$//p")
	case $from:$1 in
	check:notes) node test/check_notes.mjs && node test/check_words.mjs ;;
	check:unused) game 1024 test/unused.sh ;;
	check:routers) test/routers.sh ;;
	coop:*) game 8192 test/coop.sh "$1" ;; # friends play in real time, so friends go before the rest
	*) game 1024 timeout --foreground -k 20 -s SEGV $LONG "${GODOT:-godot}" --headless --fixed-fps 60 --script "test/test_$from.gd" -- "$1" ;;
	esac
	code=$?
	case $code in 124 | 137) echo "FAIL $1 hangs: no end after $LONG seconds" ;; esac
	return $code
}
# Zombies are random, so once in a while a test fails by chance. Only what fails twice in a row counts.
run() {
	from=$(date +%s)
	for try in 1 2; do
		[ "$1" = notes ] || room
		said=$(suite "$1" 2>&1) && ok=0 || ok=1
		case "$said" in *"SCRIPT ERROR"*) ok=1; break ;; esac # the tests go on after one, but the app may crash
		[ $ok = 0 ] && break
		[ $try = 1 ] && once=$(echo "$said" | awk -v s="$1" '/^(PASS|SLOW) /{last=$0} /^FAIL .* hangs: /{$0=$0 ", after: " last} /^FAIL /{sub(/^FAIL /, "ONCE, so " s " runs again: "); print; f=1; next} /^WRONG /{print} f && /^ /{print; next} /GDScript backtrace/{print; b=1; next} b && /\[[0-9]+\]/{print; next} {f=0; b=0}') # with the lines that say more: below, and what the chaos suite found
	done
	took=$(($(date +%s) - from))
	said=$(echo "$said" | awk '!/^SCRIPT ERROR|^ +at: / || !seen[$0]++') # each error once
	if [ "$GITHUB_ACTIONS" ]; then # each suite in a fold of the log, one after the other, and what is broken at the top of the run's page
		{
			flock 9
			echo "::group::$1 $([ $ok = 0 ] && echo passed || echo FAILED) ($took s)"
			printf '%s\n' "$once" "$said"
			echo "::endgroup::"
			[ $ok = 0 ] || echo "$said" | grep -E '^(FAIL|SCRIPT ERROR)' | sed -E "s/^FAIL //; s/^/::error title=$1::/" | head -3
		} 9> /tmp/one_at_a_time
	else
		printf '%s\n' "$once" "$said" "TOOK $1 $took s" | sed '/./,$!d'
	fi
	return $ok
}
for s in $SUITES; do
	while [ ! "$GODOT" ] && [ "$(jobs -r | wc -l)" -ge 12 ]; do sleep 0.5; done # one Docker hears of too late would be one too many
	if [ "$GODOT" ] && echo "$all" | grep -q "^coop:$s\$"; then # two games and more play in a suite with friends, in real time. Ten such suites at once took more memory than GitHub's machines have (2026-12-31), and with seven at once the games stood still for moments, and every second run failed somewhere by chance (2027-01-01)
		while [ "$(pgrep -fa 'test/coop\.sh' | awk '{print $NF}' | sort -u | wc -l)" -ge 5 ]; do sleep 1; done
		sleep 0.3
	fi
	run "$s" & pids="$pids $!"
done
status=0
for p in $pids; do wait "$p" || status=1; done
[ $status = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $status
