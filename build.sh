#!/bin/sh
# Export the web build, then: npx wrangler@4.177.0 dev -c web/wrangler.jsonc
set -e
cd "$(dirname "$0")"
mkdir -p build
touch build/.gdignore
export='--headless --export-release Web build/index.html && cp ~/.local/share/godot/export_templates/*/index.wasm.br build/'
if [ "$GODOT" ]; then # the publish workflow has its own copy, which is faster than Docker
	sh -c "$GODOT $export"
else
	docker build -q -t godot-arm - < Dockerfile
	docker run --rm -v "$PWD":/game --entrypoint sh godot-arm -c "godot $export"
fi
cp web/_headers web/.assetsignore build/
