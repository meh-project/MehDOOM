#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-title-cycle.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(D_PageTicker D_DoAdvanceDemo)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/d_main.c > "$work/cycle.inc"
cc -O0 -I "$work" tests/c_title_cycle_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_TITLE_CYCLE_REFERENCE="$work/samples.txt" mehc test -F attract_test.meh
