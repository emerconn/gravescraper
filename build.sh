#!/bin/sh
# Export the web build, then: python3 web/serve.py
set -e
cd "$(dirname "$0")"
docker build -t godot-arm - < Dockerfile
mkdir -p build
touch build/.gdignore
docker run --rm -v "$PWD":/game godot-arm --export-release Web build/index.html
cp web/isolate.js build/
