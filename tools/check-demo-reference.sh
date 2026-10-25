#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-demo.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+G_ReadDemoTiccmd\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing G_ReadDemoTiccmd\n"; print "$1\n";' reference/chocolate-doom/src/doom/g_game.c > "$work/demo.inc"
cc -O0 -I "$work" tests/c_demo_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_DEMO_REFERENCE="$work/samples.txt" mehc test -F demo_test.meh
