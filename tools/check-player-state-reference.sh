#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-player-state-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 - "$work" <<'PERL'
use strict; use warnings;
my $directory=shift;
sub read_source { open my $file,'<',$_[0] or die $!; local $/; return <$file>; }
my $source=read_source('reference/chocolate-doom/src/doom/info.c'); my @states;
while ($source =~ /\{SPR_(\w+),\s*(\d+),\s*(-?\d+),\s*\{(\w+)\},\s*(S_\w+),\s*0,\s*0\},?\s*\/\/\s*(S_\w+)/g) { push @states,[$2,$3,$4,$5,$6]; }
die "Incomplete state table\n" unless @states==967;
open my $enums,'>',"$directory/body-enum.inc" or die $!; print $enums "enum {\n";
open my $table,'>',"$directory/body-table.inc" or die $!; print $table "static state_t states[967] = {\n";
for my $index (0..$#states) {
	my ($frame,$tics,$action,$next,$name)=@{$states[$index]}; next unless $name =~ /^S_PLAY(?:_|$)/ or $name =~ /^S_(?:NULL|GIBS|PISTOL|PISTOLDOWN)$/;
	print $enums "$name=$index,\n";
	my $slot=$name eq 'S_PISTOL' || $name eq 'S_PISTOLDOWN' ? 'acp2' : 'acp1';
	print $table "[$name]={.frame=$frame,.tics=$tics,.action={.$slot=$action},.nextstate=$next},\n";
}
print $enums "};\n"; print $table "};\n";
for my $part (
	['p_mobj.c','mobj',qw(P_SetMobjState P_MobjThinker)],
	['p_inter.c','damage',qw(P_KillMobj P_DamageMobj)],
	['p_pspr.c','weapon',qw(P_SetPsprite P_DropWeapon A_Lower P_MovePsprites)],
	['p_enemy.c','actions',qw(A_PlayerScream A_XScream A_Pain A_Fall)]) {
	my ($file,$output,@names)=@$part; my $text=read_source("reference/chocolate-doom/src/doom/$file");
	open my $out,'>',"$directory/body-$output.inc" or die $!;
	for my $name (@names) { $text =~ /((?:boolean|void)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print $out "$1\n"; }
}
PERL
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_player_state_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PLAYER_STATE_REFERENCE="$work/samples.txt" mehc test -F player_state_test.meh
