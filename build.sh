#!/bin/sh
# Export the web build, then: npx wrangler@4.177.0 dev -c web/wrangler.jsonc
set -e
cd "$(dirname "$0")"
mkdir -p build
touch build/.gdignore
export='--headless --export-release Web build/index.html && cp ~/.local/share/godot/export_templates/*/index.wasm.br build/'
if [ "$GODOT" ]; then # the publish workflow has a separate copy of Godot, which is faster than Docker
	sh -c "$GODOT $export"
else
	docker build -q --provenance=false -t godot-arm - < Dockerfile # or each build gets another name, and test.sh loses count of the games in the old one
	# On a copy inside the container: through the folder the container shares with the Mac the build takes five times as long.
	docker run --rm --init --cpu-shares 4096 -v "$PWD":/game --entrypoint sh godot-arm -c "mkdir -p /tmp/g/build && cp -r game web project.godot export_presets.cfg /tmp/g && cd /tmp/g && touch build/.gdignore && godot $export && cp build/* /game/build/"
fi
cp web/_headers web/.assetsignore web/tower.html build/
