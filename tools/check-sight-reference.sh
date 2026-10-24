#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sight-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_DivlineSide P_InterceptVector2 P_CrossSubsector P_CrossBSPNode P_CheckSight)) {
  $source =~ /((?:int|fixed_t|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_sight.c > "$work/sight-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sight_reference.c -o "$work/oracle"
"$work/oracle" 1 > "$work/portal.txt"
"$work/oracle" 0 > "$work/room.txt"
"$work/oracle" 2 > "$work/corridor.txt"
MEHDOOM_SIGHT_REFERENCE="$work/portal.txt" MEHDOOM_SIGHT_ROOM_REFERENCE="$work/room.txt" MEHDOOM_SIGHT_CORRIDOR_REFERENCE="$work/corridor.txt" mehc test -F sight_test.meh
