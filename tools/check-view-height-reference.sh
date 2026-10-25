#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-view-height.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(R_InitTextureMapping R_ExecuteSetViewSize)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_main.c > "$work/view-size.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(R_DrawMaskedColumn R_DrawPSprite)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_things.c > "$work/psprite.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_view_height_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_VIEW_HEIGHT_REFERENCE="$work/samples.txt" mehc test -F view_height_test.meh
