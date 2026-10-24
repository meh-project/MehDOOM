#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-palette-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 $source =~ /(void\s+ST_doPaletteStuff\s*\(.*?\n\})/s or die "Missing ST_doPaletteStuff\n"; print "$1\n";
' reference/chocolate-doom/src/doom/st_stuff.c > "$work/palette-reference.inc"
cc -O0 -I "$work" tests/c_palette_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PALETTE_REFERENCE="$work/samples.txt" mehc test -F palette_effects_test.meh
