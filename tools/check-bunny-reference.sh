#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-bunny.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(F_DrawPatchCol F_BunnyScroll)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/f_finale.c > "$work/bunny.inc"
cc -O0 -I "$work" tests/c_bunny_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_BUNNY_REFERENCE="$work/samples.txt" mehc test -F bunny_reference_test.meh
