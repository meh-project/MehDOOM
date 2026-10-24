#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-intermission-animation.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $type (qw(animenum_t point_t anim_t)) { $s =~ /(typedef\s+(?:enum|struct)\s*\{[^{}]*\}\s*\Q$type\E;)/s or die "Missing $type\n"; print "$1\n"; } $s =~ /(#define ANIM\(.*?static anim_t \*anims\[NUMEPISODES\]\s*=\s*\{.*?\n\};)/s or die "Missing animation tables\n"; print "$1\n"; for my $name (qw(WI_initAnimatedBack WI_updateAnimatedBack)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/wi_stuff.c > "$work/animations.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src tests/c_intermission_animation_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_INTERMISSION_ANIMATION_REFERENCE="$work/samples.txt" mehc test -F intermission_animation_test.meh
