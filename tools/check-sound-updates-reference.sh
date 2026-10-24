#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sound-updates.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-sound-reference.pl "$work"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sound_updates_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SOUND_UPDATES_REFERENCE="$work/samples.txt" mehc test -F audio_test.meh
