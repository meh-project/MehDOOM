#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-monster-actions.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(A_FaceTarget A_CPosRefire A_SpidRefire A_Scream A_XScream A_Pain A_PlayerScream A_PosAttack A_SPosAttack A_CPosAttack)) { $source =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/actions.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_SpawnPuff\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_SpawnPuff\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/puff.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_monster_actions_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_MONSTER_ACTIONS_REFERENCE="$work/samples.txt" mehc test -F monster_actions_test.meh
