#!/bin/sh
# Runs ffmpeg, ffprobe or sox in Docker, on files in this checkout:
#   test/audio.sh sox reference/a.wav -n stat
#   test/audio.sh ffmpeg -i reference/a.mp3 reference/a.wav
# The container has no speakers and no network. To play a file on macOS, use afplay.
set -e
cd "$(dirname "$0")/.."
docker build -q -t gravescraper-audio - > /dev/null << 'E'
FROM alpine:3.23
RUN apk add --no-cache ffmpeg sox
E
exec docker run --rm --network none -v "$PWD":/game -w /game gravescraper-audio "$@"
