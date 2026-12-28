#!/bin/sh
# Puts this version of the game on a store: ./upload.sh itch. Builds the apps for Mac, Windows and Linux into build/apps, one folder each, and hands the folders to
# store/<name>/upload.sh. An upload is a release to other people. DRY=--dry-run ./upload.sh itch sends nothing.
set -e
cd "$(dirname "$0")"
to=${1:-itch}
[ -f "store/$to/upload.sh" ] || { echo "No such store. There are: $(cd store && ls -d */ | grep -v shared | tr -d '/\n')"; exit 1; }
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
[ "$RELEASE" ] || version="$version+$(git rev-parse --short=7 HEAD)" # as the game says on the screen (version.gd)
FOR="Mac Windows Linux" ./build.sh
rm -rf build/apps
mkdir -p build/apps/mac build/apps/windows build/apps/linux
cp -Rc build/Gravescraper.app build/apps/mac/
cp build/Gravescraper.exe build/apps/windows/
cp build/Gravescraper.x86_64 build/apps/linux/
# Passing on Godot means passing on the licences of Godot and of everything inside Godot
docker run --rm -v "$PWD/store":/store:ro godot-arm --script /store/licences.gd 2>/dev/null | sed -n '/^LICENCES$/,$p' | tail -n +2 > build/apps/Licences.txt
[ -s build/apps/Licences.txt ]
for one in mac windows linux; do cp build/apps/Licences.txt build/apps/$one/; done
. "store/$to/upload.sh"
