#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sound-position.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
	for my $name (qw(R_PointToAngle R_PointToAngle2)) { $source =~ /(angle_t\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/r_main.c > "$work/angle.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(S_CLIPPING_DIST S_CLOSE_DIST S_ATTENUATOR S_STEREO_SWING)) { $source =~ /^(#define\s+\Q$name\E\s+[^\n]+)/m or die "Missing $name\n"; print "$1\n"; }
	$source =~ /(static int S_AdjustSoundParams\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing S_AdjustSoundParams\n"; print "$1\n";
' reference/chocolate-doom/src/doom/s_sound.c > "$work/position.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sound_position_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SOUND_POSITION_REFERENCE="$work/samples.txt" mehc test -F sound_position_test.meh
