#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-fuzz-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 $source =~ /(int\s+fuzzoffset\[FUZZTABLE\].*?\};)/s or die "Missing fuzz offsets\n"; print "$1\n";
 $source =~ /(void\s+R_DrawFuzzColumn\s*\(.*?\n\})/s or die "Missing R_DrawFuzzColumn\n"; print "$1\n";
' reference/chocolate-doom/src/doom/r_draw.c > "$work/fuzz-reference.inc"
cc -O0 -I "$work" tests/c_fuzz_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_FUZZ_REFERENCE="$work/samples.txt" mehc test -F weapon_view_test.meh
