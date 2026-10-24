#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-monster-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_CheckMissileRange P_LookForPlayers A_Look)) {
  $source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/monster-reference.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>; $source =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
 for my $name (qw(R_PointToAngle R_PointToAngle2)) { $source =~ /(angle_t\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/r_main.c > "$work/monster-angle.inc"
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 $source =~ /(fixed_t\s+P_AproxDistance\s*\(.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c >> "$work/monster-angle.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_monster_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_MONSTER_REFERENCE="$work/samples.txt" mehc test -F monster_decisions_test.meh
