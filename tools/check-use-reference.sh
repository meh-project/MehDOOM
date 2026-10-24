#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-use-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_PointOnLineSide P_PointOnDivlineSide P_MakeDivline P_InterceptVector P_LineOpening PIT_AddLineIntercepts P_TraverseIntercepts P_BlockLinesIterator P_PathTraverse)) {
		$source =~ /((?:int|void|fixed_t|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/use-path.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(PTR_UseTraverse P_UseLines)) {
		$source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_map.c > "$work/use-traverse.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_use_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_USE_REFERENCE="$work/samples.txt" mehc test -F use_trace_test.meh
