#!/bin/sh
# Puts this version of the game on a store: scripts/upload.sh itch, or scripts/upload.sh all for every store. Builds the apps for Mac, Windows and Linux into build/apps, one
# folder each, and hands the folders to store/<name>/upload.sh. An upload is a release to other people. DRY=--dry-run scripts/upload.sh itch sends nothing.
# On Linux with GODOT=, as build.sh: the workflow "Release the game" uploads from there, in two steps, because Epic's tool runs on another kind of machine than Godot here:
#   scripts/upload.sh build           only builds the apps
#   BUILT=1 scripts/upload.sh epic    only uploads the apps that are in build/apps
set -e
cd "$(dirname "$0")/.."
stores=$(cd store && ls */upload.sh | xargs -n 1 dirname)
to=${1:-itch}
[ "$to" != all ] || to=$stores
[ "$to" != build ] || to=
for one in $to; do [ -f "store/$one/upload.sh" ] || { echo "No such store: $one. There are:" $stores; exit 1; }; done
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
[ "$RELEASE" ] || version="$version+$(git rev-parse --short=7 HEAD)" # as the game says on the screen (version.gd)
export version DRY
if [ ! "$BUILT" ]; then
	FOR_STORES=1 FOR="Mac Windows Linux" scripts/build.sh
	rm -rf build/apps
	mkdir -p build/apps/mac build/apps/windows build/apps/linux
	if [ "$(uname)" = Darwin ]; then
		cp -Rc build/Gravescraper.app build/apps/mac/
	else
		unzip -q build/Gravescraper.zip -d build/apps/mac
	fi
	cp build/Gravescraper.exe build/apps/windows/
	cp build/Gravescraper.x86_64 build/apps/linux/
	# Passing on Godot means passing on the licences of Godot and of everything inside Godot
	${GODOT:-docker run --rm -v "$PWD/store":/game/store:ro godot-arm} --headless --script store/licences.gd 2>/dev/null | sed -n '/^LICENCES$/,$p' | tail -n +2 > build/apps/Licences.txt
	[ -s build/apps/Licences.txt ]
	for one in mac windows linux; do cp build/apps/Licences.txt build/apps/$one/; done
fi
for one in $to; do
	sh -e "store/$one/upload.sh" || missing="$missing $one" # the other stores get the game all the same
done
[ ! "$missing" ] || { echo "The upload went wrong for:$missing"; exit 1; }
