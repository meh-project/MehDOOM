#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-missile-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_CheckMissileSpawn P_SpawnMissile)) { $source =~ /((?:void|mobj_t\*)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n\n"; }
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/missile-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>; $source =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
	for my $name (qw(R_PointToAngle R_PointToAngle2)) { $source =~ /(angle_t\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n\n"; }
' reference/chocolate-doom/src/doom/r_main.c > "$work/missile-angle-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>; $source =~ /(fixed_t\s+P_AproxDistance\s*\(.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_maputl.c >> "$work/missile-angle-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_missile_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_MISSILE_REFERENCE="$work/samples.txt" mehc test -F missile_reference_test.meh
