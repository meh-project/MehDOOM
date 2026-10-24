#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-intermission-marker.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(static point_t lnodes\[NUMEPISODES\]\[NUMMAPS\]\s*=\s*\{.*?\n\};)/s or die "Missing map nodes\n"; print "$1\n"; $s =~ /(void\s+WI_drawOnLnode\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing WI_drawOnLnode\n"; print "$1\n";' reference/chocolate-doom/src/doom/wi_stuff.c > "$work/marker.inc"
cc -O0 -I "$work" tests/c_intermission_marker_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_INTERMISSION_MARKER_REFERENCE="$work/samples.txt" mehc test -F intermission_marker_test.meh
