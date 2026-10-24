#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-vertical-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 $source =~ /(void\s+P_ZMovement\s*\(.*?\n\})/s or die "Missing P_ZMovement\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/vertical-reference.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 $source =~ /(fixed_t\s+P_AproxDistance\s*\(.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/distance-reference.inc"
cc -O0 -fwrapv -I "$work" tests/c_vertical_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_VERTICAL_REFERENCE="$work/samples.txt" mehc test -F vertical_test.meh
