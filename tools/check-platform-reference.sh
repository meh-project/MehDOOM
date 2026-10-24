#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
oracle_source=${1:-c_platform_reference.c}
test_source=${2:-platform_reference_test.meh}
work=$(mktemp -d /tmp/mehdoom-platform-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(boolean\s+P_ThingHeightClip\s*\(.*?\n\})/s or die "Missing P_ThingHeightClip\n";
	print "$1\n";
' reference/chocolate-doom/src/doom/p_map.c > "$work/height-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(result_e\s+T_MovePlane\s*\(.*?\n\})/s or die "Missing T_MovePlane\n";
	print "$1\n";
' reference/chocolate-doom/src/doom/p_floor.c > "$work/plane-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+T_PlatRaise\s*\(.*?\n\})/s or die "Missing T_PlatRaise\n";
	print "$1\n";
' reference/chocolate-doom/src/doom/p_plats.c > "$work/platform-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+T_MoveCeiling\s*\(.*?\n\})/s or die "Missing T_MoveCeiling\n";
	print "$1\n";
' reference/chocolate-doom/src/doom/p_ceilng.c > "$work/ceiling-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+T_VerticalDoor\s*\(.*?\n\})/s or die "Missing T_VerticalDoor\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_doors.c > "$work/door-reference.inc"
cc -O0 -fwrapv -I "$work" "tests/$oracle_source" -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PLATFORM_REFERENCE="$work/samples.txt" mehc test -F "$test_source"
