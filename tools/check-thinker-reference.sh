#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-thinker-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_InitThinkers P_AddThinker P_RemoveThinker P_RunThinkers)) {
		$source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/p_tick.c > "$work/thinker-reference.inc"
cc -O0 -I "$work" tests/c_thinker_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_THINKER_REFERENCE="$work/samples.txt" mehc test -F thinker_test.meh
