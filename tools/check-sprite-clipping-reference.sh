#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sprite-clipping.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg; $s =~ /(int\s+fuzzoffset\[FUZZTABLE\].*?\};)/s or die "Missing fuzz offsets\n"; print "$1\n"; for my $name (qw(R_DrawColumn R_DrawFuzzColumn)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_draw.c > "$work/clip-columns.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(R_DrawMaskedColumn R_DrawSprite)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_things.c > "$work/sprite-clipping.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(int\s+R_PointOnSegSide\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing R_PointOnSegSide\n"; print "$1\n";' reference/chocolate-doom/src/doom/r_main.c > "$work/clip-side.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sprite_clipping_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SPRITE_CLIPPING_REFERENCE="$work/samples.txt" mehc test -F sprite_clipping_test.meh
