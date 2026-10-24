#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-brain-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_LookForPlayers A_BrainSpit A_SpawnFly A_SpawnSound A_BrainExplode A_BrainScream)) { $source =~ /((?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/brain.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_SubstNullMobj P_CheckMissileSpawn P_SpawnMissile)) { $source =~ /((?:void\s+|mobj_t\s*\*\s*)\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/spawn.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(fixed_t\s+P_AproxDistance\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/distance.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_brain_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_BRAIN_REFERENCE="$work/samples.txt" mehc test -F brain_reference_test.meh
