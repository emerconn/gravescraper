#!/bin/sh
# Export the web build, then: python3 web/serve.py
set -e
cd "$(dirname "$0")"
mkdir -p build
touch build/.gdignore
if [ "$GODOT" ]; then # the publish workflow has its own copy, which is faster than Docker
	"$GODOT" --headless --export-release Web build/index.html
else
	docker build -t godot-arm - < Dockerfile
	docker run --rm -v "$PWD":/game godot-arm --export-release Web build/index.html
fi
cp web/isolate.js build/
