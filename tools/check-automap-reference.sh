#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-automap-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(\#define REDS\b.*?\#define GRIDCOLORS[^\n]*)/s or die "Missing automap colours\n"; print "$1\n";
	$source =~ /(\#define R \(\(8\*PLAYERRADIUS\)\/7\).*?mline_t thintriangle_guy\[\].*?\#undef R)/s or die "Missing automap characters\n"; print "$1\n";
	for my $name (qw(AM_drawWalls AM_rotate AM_drawLineCharacter)) {
		$source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/am_map.c > "$work/automap-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_automap_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_AUTOMAP_REFERENCE="$work/samples.txt" mehc test -F automap_test.meh
