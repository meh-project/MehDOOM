use strict; use warnings; my $directory=shift;
sub source { open my $file,'<',$_[0] or die $!; local $/; return <$file>; }
my $angle=source('reference/chocolate-doom/src/doom/r_main.c');
$angle =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
open my $angles,'>',"$directory/angle.inc" or die $!;
for my $name (qw(R_PointToAngle R_PointToAngle2)) { $angle =~ /(angle_t\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print $angles "$1\n"; }
my $sound=source('reference/chocolate-doom/src/doom/s_sound.c');
open my $position,'>',"$directory/position.inc" or die $!;
for my $name (qw(S_CLIPPING_DIST S_CLOSE_DIST S_ATTENUATOR S_STEREO_SWING NORM_SEP)) { $sound =~ /^(#define\s+\Q$name\E\s+[^\n]+)/m or die "Missing $name\n"; print $position "$1\n"; }
$sound =~ /(static int S_AdjustSoundParams\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing S_AdjustSoundParams\n"; print $position "$1\n";
open my $updates,'>',"$directory/updates.inc" or die $!;
for my $name (qw(S_StopChannel S_StopSound S_UpdateSounds)) { $sound =~ /((?:static\s+)?void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print $updates "$1\n"; }
