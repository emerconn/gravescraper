#!/bin/sh
# Run every check at once. Needs a fresh ./build.sh, Node 22+ and Chrome.
cd "$(dirname "$0")"
godot() { docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- "$1"; }
godot rules & a=$!
godot bot & b=$!
godot floors & d=$!
godot guns & e=$!
node test/test_web.mjs & c=$!
status=0
for p in $a $b $c $d $e; do wait $p || status=1; done
[ $status = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $status
