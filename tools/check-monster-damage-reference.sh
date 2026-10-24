#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-monster-damage.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(P_KillMobj P_DamageMobj)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/p_inter.c > "$work/damage.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(A_Scream A_Pain A_Fall A_XScream)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/p_enemy.c > "$work/actions.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; print "static const char *actions[NUMSTATES]={\n"; my $count=0; while ($s =~ /\{SPR_\w+,\s*\d+,\s*-?\d+,\s*\{(\w+)\},\s*S_\w+,\s*0,\s*0\},?\s*\/\/\s*(S_\w+)/g) { print "[$2]=\"$1\",\n"; $count++; } die "Incomplete action table\n" unless $count==967; print "};\n";' reference/chocolate-doom/src/doom/info.c > "$work/action-names.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_monster_damage_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_MONSTER_DAMAGE_REFERENCE="$work/samples.txt" mehc test -F monster_damage_reference_test.meh
