#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sound-start.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-sound-reference.pl "$work"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(Clamp S_StartSound)) { $s =~ /((?:static\s+)?(?:int|void)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; my $body=$1; if($name eq "S_StartSound") { $body =~ s/pitch = Clamp\(pitch\);/pitch = Clamp(pitch); prepared_pitch = pitch;/ or die "Missing pitch observation\n"; } print "$body\n"; }' reference/chocolate-doom/src/doom/s_sound.c > "$work/start.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_sound_start_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SOUND_START_REFERENCE="$work/samples.txt" mehc test -F sound_start_test.meh
