#!/bin/sh
# Builds the game into build/ of this folder: scripts/build.sh makes the Mac app. FOR="Mac Windows Linux" scripts/build.sh makes all the apps.
set -e
cd "$(dirname "$0")/.."
FOR="${FOR:-Mac}"
if pgrep -qf "$PWD/build/Gravescraper.app/" 2>/dev/null; then
	echo "The game is running, and nobody may replace the app until the game is closed."
	exit 1
fi
mkdir -p build
touch build/.gdignore
all=''
for one in $FOR; do
	case $one in Mac) file=Gravescraper.zip ;; Windows) file=Gravescraper.exe ;; Linux) file=Gravescraper.x86_64 ;; esac
	all="$all && godot --headless --export-release $one build/$file"
done
# The app says which commit the app is made of (version.gd). RELEASE=1 leaves the commit out: then the number is enough.
commit=''
[ "$RELEASE" ] || commit=$(git rev-parse --short=7 HEAD)$([ -z "$(git status --porcelain --untracked-files=no)" ] || echo .changed)
# FOR_STORES=1 (upload.sh) leaves the page with the things to try out of the apps.
trials=true
[ ! "$FOR_STORES" ] || trials=false
says="grep -v '^config/commit=\|^config/trials=' project.godot | sed 's#^config/version=.*#&\\nconfig/commit=\"$commit\"\\nconfig/trials=$trials#' > project.new && mv project.new project.godot"
# SHADERS=folder (release.yml) puts finished shaders into the Windows app (scripts/shaders/plugin.gd), so the first start is shorter.
[ ! -d "$SHADERS" ] || says="$says && printf '\\n[editor_plugins]\\n\\nenabled=PackedStringArray(\"res://scripts/shaders/plugin.cfg\")\\n' >> project.godot"
if [ "$GODOT" ]; then # the workflow has a separate copy of Godot, which is faster than Docker
	cp project.godot build/project.kept
	sh -c "$says $(echo "$all" | sed "s#godot --headless#$GODOT --headless#g")" && ok=0 || ok=1
	mv build/project.kept project.godot
	[ $ok = 0 ]
else
	docker build -q --provenance=false -t godot-arm - < Dockerfile # or each build gets another name, and test.sh loses count of the games in the old one
	# On a copy inside the container: through the folder the container shares with the Mac the build takes five times as long.
	docker run --rm --init --cpu-shares 4096 -v "$PWD":/game -e SHADERS="${SHADERS:+/game/$SHADERS}" --entrypoint sh godot-arm -c "mkdir -p /tmp/g/build && cp -r game scripts project.godot export_presets.cfg /tmp/g && cd /tmp/g && touch build/.gdignore && $says $all && cp -r build/* /game/build/"
fi
if [ -e build/Gravescraper.zip ] && [ "$(uname)" = Darwin ]; then
	rm -rf build/Gravescraper.app
	unzip -q -o build/Gravescraper.zip -d build
	rm build/Gravescraper.zip
fi
