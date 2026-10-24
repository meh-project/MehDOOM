#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-monster-spawn.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 - "$work" <<'PERL'
use strict; use warnings; my $directory=shift;
for my $part (
	['p_mobj.c','spawn',qw(P_SpawnMobj P_NightmareRespawn)],
	['p_enemy.c','pain',qw(A_SkullAttack A_PainShootSkull A_PainAttack A_PainDie A_Fall)],
	['p_map.c','try',qw(P_TryMove)],
	['p_inter.c','damage',qw(P_KillMobj P_DamageMobj)],
	['p_maputl.c','links',qw(P_UnsetThingPosition P_SetThingPosition P_PointOnLineSide)],
	['p_tick.c','thinkers',qw(P_InitThinkers P_AddThinker)]) {
	my ($file,$name,@functions)=@$part; open my $in,'<',"reference/chocolate-doom/src/doom/$file" or die $!; local $/; my $text=<$in>;
	open my $out,'>',"$directory/spawn-$name.inc" or die $!;
	for my $function (@functions) { $text =~ /((?:void|boolean|int|mobj_t\s*\*)\s*\b\Q$function\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $function\n"; print $out "$1\n"; }
}
PERL
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_monster_spawn_reference.c -o "$work/oracle"
"$work/oracle" > "$work/pain.txt"
"$work/oracle" nightmare > "$work/nightmare.txt"
MEHDOOM_PAIN_SPAWN_REFERENCE="$work/pain.txt" MEHDOOM_NIGHTMARE_SPAWN_REFERENCE="$work/nightmare.txt" mehc test -F monster_spawn_test.meh
