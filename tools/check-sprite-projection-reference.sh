#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sprite-projection.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+R_ProjectSprite\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing R_ProjectSprite\n"; my $f=$1; $f =~ /(tx -= spriteoffset\[lump\];.*?vis->patch = lump;)/s or die "Missing sprite column projection\n"; print "$1\n";' reference/chocolate-doom/src/doom/r_things.c > "$work/sprite-columns.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sprite_projection_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SPRITE_PROJECTION_REFERENCE="$work/samples.txt" mehc test -F sprite_order_test.meh
