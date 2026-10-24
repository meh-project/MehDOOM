#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sound-channels.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(S_StopChannel S_StopSound S_GetChannel)) { $source =~ /((?:static\s+)?(?:void|int)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/s_sound.c > "$work/channels.inc"
perl -e 'while (<>) { if (/^\s*SOUND(?:_LINK)?\("([^"]+)",\s*(\d+)/ && $1 ne "none") { print uc($1)," $2\n"; } }' reference/chocolate-doom/src/doom/sounds.c > "$work/priorities.txt"
cc -O0 -I "$work" tests/c_sound_channels_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SOUND_CHANNEL_REFERENCE="$work/samples.txt" MEHDOOM_SOUND_PRIORITY_REFERENCE="$work/priorities.txt" mehc test -F sound_channels_test.meh
