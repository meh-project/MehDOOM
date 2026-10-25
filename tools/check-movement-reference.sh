#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-movement-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings;
	my $source=<>;
	for my $name ("P_Thrust", "P_MovePlayer") {
		$source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n";
		print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/p_user.c > "$work/player-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_XYMovement\s*\(.*?\n\})/s or die "Missing P_XYMovement\n";
	print "$1\n";
' reference/chocolate-doom/src/doom/p_mobj.c >> "$work/player-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src \
	tests/c_movement_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
"$work/oracle" recorded > "$work/recorded.txt"
MEHDOOM_MOVEMENT_REFERENCE="$work/samples.txt" MEHDOOM_RECORDED_MOVEMENT_REFERENCE="$work/recorded.txt" mehc test movement_reference_test.meh
