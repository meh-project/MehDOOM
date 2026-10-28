#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(pkg-config --modversion vorbis)" = 1.3.7 ]
[ "$(pkg-config --modversion ogg)" = 1.3.6 ]
work=$(mktemp -d /tmp/mehdoom-vorbis-check.XXXXXX)
trap 'rm -rf "$work"' EXIT
cc -O2 $(pkg-config --cflags vorbisfile) tests/c_vorbis_reference.c $(pkg-config --libs vorbisfile vorbis ogg) -o "$work/reference"
for source in tests/vorbis/*.ogg; do "$work/reference" "$source" > "$work/$(basename "$source").pcm"; done
MEHDOOM_VORBIS_REFERENCE="$work" mehc test vorbis_test.meh
