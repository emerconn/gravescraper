#!/bin/sh
# Run every check at once. Needs a fresh ./build.sh, Node 22+ and Chrome. SUITES="rules guns" runs only those.
cd "$(dirname "$0")"
run() {
	if [ "$1" = web ]; then
		node test/test_web.mjs
	elif [ "$GODOT" ]; then # as in build.sh
		$GODOT --headless --fixed-fps 60 --script test/test_fps.gd -- "$1"
	else
		docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- "$1"
	fi
}
[ "$SUITES" ] || SUITES="rules bot floors guns web"
for s in $SUITES; do run "$s" & pids="$pids $!"; done
status=0
for p in $pids; do wait "$p" || status=1; done
[ $status = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $status
