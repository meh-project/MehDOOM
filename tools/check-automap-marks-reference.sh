#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-automap-marks.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(AM_addMark AM_clearMarks)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/am_map.c > "$work/marks.inc"
cc -O0 -I "$work" tests/c_automap_marks_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_AUTOMAP_MARKS_REFERENCE="$work/samples.txt" mehc test -F automap_marks_test.meh
