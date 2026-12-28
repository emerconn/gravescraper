#!/bin/sh
# Puts this version of the game on https://emerconn.itch.io/gravescraper, for the friends who test the game: builds the apps for Mac, Windows and Linux and sends
# each. Only what has changed since the last upload goes over the line. The first time itch.io opens in the browser and asks who you are.
set -e
cd "$(dirname "$0")"
V=15.32.0 SUM=f1c460f08c02686b49f8da74344e5578ece9ea1a8bae1779445b5d98e0a794b3 # itch.io's tool. A new version needs a new sum: shasum -a 256
butler=build/butler/$V/butler
if [ ! -x $butler ]; then
	mkdir -p build/butler/$V
	curl -fsSL -o build/butler/$V.zip https://broth.itch.zone/butler/darwin-arm64/$V/archive/default
	echo "$SUM  build/butler/$V.zip" | shasum -a 256 -c -
	unzip -qo build/butler/$V.zip -d build/butler/$V
	rm build/butler/$V.zip
fi
FOR="Mac Windows Linux" ./build.sh
rm -rf build/itch
mkdir -p build/itch/mac build/itch/windows build/itch/linux # each app in an empty folder: butler sends whole folders
cp -Rc build/Gravescraper.app build/itch/mac/
cp build/Gravescraper.exe build/itch/windows/
cp build/Gravescraper.x86_64 build/itch/linux/
for one in mac windows linux; do # the name says which platform the file is for
	$butler push build/itch/$one emerconn/gravescraper:$one --userversion "$(git describe --always --dirty)" $DRY
done
