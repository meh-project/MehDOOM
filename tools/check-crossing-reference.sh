#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-crossing-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(int\s+P_PointOnLineSide\s*\(.*?\n\})/s or die "Missing P_PointOnLineSide\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/crossing-side.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(boolean\s+P_TryMove\s*\(.*?\n\})/s or die "Missing P_TryMove\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_map.c > "$work/crossing-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_crossing_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_CROSSING_REFERENCE="$work/samples.txt" mehc test -F crossing_test.meh
