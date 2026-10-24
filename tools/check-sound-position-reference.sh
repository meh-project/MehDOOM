#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sound-position.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-sound-reference.pl "$work"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sound_position_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SOUND_POSITION_REFERENCE="$work/samples.txt" mehc test -F sound_position_test.meh
