#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-weapon-pose-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 - "$work" <<'PERL'
use strict; use warnings;
my $directory=shift;
sub source { open my $file,'<',$_[0] or die $!; local $/; return <$file>; }
my $text=source('reference/chocolate-doom/src/doom/info.c'); my @states;
while ($text =~ /\{SPR_(\w+),\s*(\d+),\s*(-?\d+),\s*\{(\w+)\},\s*(S_\w+),\s*0,\s*0\},?\s*\/\/\s*(S_\w+)/g) { push @states,[$3,$4,$5,$6]; }
die "Incomplete state table\n" unless @states==967;
open my $enums,'>',"$directory/pose-enum.inc" or die $!; print $enums "enum {\n";
open my $table,'>',"$directory/pose-table.inc" or die $!; print $table "static state_t states[967] = {\n";
for my $index (0..$#states) {
	my ($tics,$action,$next,$name)=@{$states[$index]}; print $enums "$name=$index,\n";
	$action='NULL' unless $action =~ /^A_(?:WeaponReady|Lower|Raise)$/;
	print $table "[$name]={.tics=$tics,.action={.acp2=$action},.nextstate=$next},\n";
}
print $enums "};\n"; print $table "};\n";
$text=source('reference/chocolate-doom/src/doom/p_pspr.c');
open my $out,'>',"$directory/pose-reference.inc" or die $!;
for my $name (qw(P_SetPsprite P_BringUpWeapon P_FireWeapon A_WeaponReady A_Lower A_Raise P_MovePsprites P_SetupPsprites)) {
	$text =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print $out "$1\n";
}
PERL
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_weapon_pose_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
"$work/oracle" setup > "$work/setup.txt"
MEHDOOM_WEAPON_POSE_REFERENCE="$work/samples.txt" MEHDOOM_WEAPON_SETUP_REFERENCE="$work/setup.txt" mehc test -F weapon_pose_test.meh
