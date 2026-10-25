#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-weapon-raster.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg; $s =~ /(int\s+fuzzoffset\[FUZZTABLE\].*?\};)/s or die "Missing fuzz offsets\n"; print "$1\n"; for my $name (qw(R_DrawColumn R_DrawFuzzColumn)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_draw.c > "$work/weapon-columns.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(R_DrawMaskedColumn R_DrawVisSprite R_DrawPSprite)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_things.c > "$work/weapon-raster.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_weapon_raster_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_WEAPON_RASTER_REFERENCE="$work/samples.txt" mehc test -F weapon_raster_test.meh
