#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-projectile-actions.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /^(#define\s+FATSPREAD[^\n]+)/m or die "Missing FATSPREAD\n"; print "$1\n";
	for my $name (qw(A_FaceTarget P_CheckMeleeRange A_TroopAttack A_HeadAttack A_BruisAttack A_CyberAttack A_BspiAttack A_SkelMissile A_SkelWhoosh A_SkelFist A_FatRaise A_FatAttack1 A_FatAttack2 A_FatAttack3)) { $source =~ /((?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/actions.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_SubstNullMobj P_CheckMissileSpawn P_SpawnMissile)) { $source =~ /((?:void\s+|mobj_t\s*\*\s*)\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/spawn.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(fixed_t\s+P_AproxDistance\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/distance.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_projectile_actions_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PROJECTILE_ACTIONS_REFERENCE="$work/samples.txt" mehc test -F projectile_actions_test.meh
