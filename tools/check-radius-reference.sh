#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-radius-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_UnsetThingPosition P_SetThingPosition P_BlockThingsIterator)) {
  $source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/radius-blocks.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(PIT_RadiusAttack P_RadiusAttack)) {
  $source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_map.c > "$work/radius-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_radius_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_RADIUS_REFERENCE="$work/samples.txt" mehc test -F radius_test.meh
