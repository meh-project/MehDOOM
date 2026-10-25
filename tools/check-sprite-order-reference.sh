#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sprite-order.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+R_SortVisSprites\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing R_SortVisSprites\n"; print "$1\n";' reference/chocolate-doom/src/doom/r_things.c > "$work/sprite-order.inc"
cc -O0 -I "$work" tests/c_sprite_order_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SPRITE_ORDER_REFERENCE="$work/samples.txt" mehc test -F sprite_order_test.meh
