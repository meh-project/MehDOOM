#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-navigation-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_Move P_TryWalk P_NewChaseDir)) {
		$source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/navigation-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_navigation_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_NAVIGATION_REFERENCE="$work/samples.txt" mehc test -F monster_navigation_test.meh
