#!/bin/sh
# Export the web build, then: python3 serve.py
set -e
cd "$(dirname "$0")"
docker build -t godot-arm docker
mkdir -p build
touch build/.gdignore
docker run --rm -v "$PWD":/game godot-arm --export-release Web build/index.html
cp isolate.js build/
