#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-intermission-count.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(WI_initNoState WI_updateNoState WI_initShowNextLoc WI_updateShowNextLoc WI_initStats WI_updateStats WI_drawNoState)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/wi_stuff.c > "$work/count.inc"
cc -O0 -I reference/chocolate-doom/src -I "$work" tests/c_intermission_count_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_INTERMISSION_COUNT_REFERENCE="$work/samples.txt" mehc test -F intermission_count_test.meh
