#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-impact-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_SpawnPuff P_SpawnBlood)) {
  $source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/impact-reference.inc"
perl -ne '
 if (/\{SPR_(?:BLUD|PUFF),[^,]+,(-?\d+),.*\/\/ (S_(?:BLOOD|PUFF)\d)/) { print "case $2: return $1;\n"; }
' reference/chocolate-doom/src/doom/info.c > "$work/impact-tics.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_impact_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_IMPACT_REFERENCE="$work/samples.txt" mehc test -F impact_effects_test.meh
