#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-sprite}
case "$mode" in sprite|masked) ;; *) echo 'usage: check-sprite-post-reference.sh [sprite|masked]' >&2; exit 2 ;; esac
work=$(mktemp -d /tmp/mehdoom-sprite-post.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg; $s =~ /(int\s+fuzzoffset\[FUZZTABLE\].*?\};)/s or die "Missing fuzz offsets\n"; print "$1\n"; for my $name (qw(R_DrawColumn R_DrawFuzzColumn)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/r_draw.c > "$work/draw-post.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+R_DrawMaskedColumn\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing R_DrawMaskedColumn\n"; print "$1\n";' reference/chocolate-doom/src/doom/r_things.c > "$work/masked-post.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sprite_post_reference.c -o "$work/oracle"
"$work/oracle" "$mode" > "$work/samples.txt"
if [ "$mode" = masked ]; then
	MEHDOOM_MASKED_POST_REFERENCE="$work/samples.txt" mehc test -F sprite_posts_test.meh --run testMaskedWallPostReference
else
	MEHDOOM_SPRITE_POST_REFERENCE="$work/samples.txt" mehc test -F sprite_posts_test.meh
fi
