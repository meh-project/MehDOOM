use strict; use warnings; my $directory=shift;
sub source { open my $file,'<',$_[0] or die $!; local $/; return <$file>; }
my $text=source('reference/chocolate-doom/src/doom/info.c');
$text =~ /(mobjinfo_t mobjinfo\[NUMMOBJTYPES\]\s*=\s*\{.*?\n\};)/s or die "Missing actor info\n";
open my $types,'>',"$directory/vile-info.inc" or die $!; print $types "$1\n";
open my $states,'>',"$directory/vile-states.inc" or die $!; print $states "state_t states[NUMSTATES] = {\n";
my $count=0; while ($text =~ /\{(SPR_\w+),\s*(\d+),\s*(-?\d+),\s*\{\w+\},\s*(S_\w+),\s*0,\s*0\},?\s*\/\/\s*(S_\w+)/g) { print $states "[$5]={.sprite=$1,.frame=$2,.tics=$3,.nextstate=$4},\n"; $count++; }
die "Incomplete state table\n" unless $count==967; print $states "};\n";
for my $part (
	['p_enemy.c','vile',qw(PIT_VileCheck A_VileChase A_FaceTarget P_CheckMeleeRange)],
	['p_map.c','position',qw(PIT_CheckLine PIT_CheckThing P_CheckPosition)],
	['p_maputl.c','services',qw(P_LineOpening P_BlockThingsIterator P_AproxDistance)],
	['r_main.c','angle',qw(R_PointToAngle R_PointToAngle2)]) {
	my ($file,$name,@functions)=@$part; $text=source("reference/chocolate-doom/src/doom/$file");
	$text =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg if $file eq 'r_main.c';
	open my $out,'>',"$directory/vile-$name.inc" or die $!;
	for my $function (@functions) { $text =~ /((?:void|boolean|fixed_t|angle_t)\s+\Q$function\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $function\n"; print $out "$1\n"; }
}
