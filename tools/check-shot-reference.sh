#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-shot-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_PointOnLineSide P_PointOnDivlineSide P_MakeDivline P_InterceptVector P_LineOpening PIT_AddLineIntercepts PIT_AddThingIntercepts P_TraverseIntercepts)) {
  $source =~ /((?:int|void|fixed_t|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/shot-path.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_UnsetThingPosition P_SetThingPosition P_BlockLinesIterator P_BlockThingsIterator P_PathTraverse)) {
  $source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/shot-blocks.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(PTR_AimTraverse PTR_ShootTraverse P_AimLineAttack P_LineAttack)) {
  $source =~ /((?:void|fixed_t|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_map.c > "$work/shot-traverse.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_BulletSlope A_BFGSpray)) {
  $source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_pspr.c > "$work/bullet-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_shot_reference.c -o "$work/oracle"
"$work/oracle" 0 > "$work/samples.txt"
"$work/oracle" 1 > "$work/blocks.txt"
MEHDOOM_SHOT_REFERENCE="$work/samples.txt" MEHDOOM_SHOT_BLOCK_REFERENCE="$work/blocks.txt" mehc test -F shot_trace_test.meh
