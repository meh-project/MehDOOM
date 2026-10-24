#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-vile-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_vile_reference.c -o "$work/oracle"
"$work/oracle" > "$work/vile.txt"
"$work/oracle" melee > "$work/melee.txt"
MEHDOOM_VILE_REFERENCE="$work/vile.txt" MEHDOOM_MONSTER_MELEE_REFERENCE="$work/melee.txt" mehc test -F vile_reference_test.meh
