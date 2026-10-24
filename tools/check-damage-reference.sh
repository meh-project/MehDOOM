#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-damage-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_DamageMobj\s*\(.*?\n\})/s or die "Missing P_DamageMobj\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_inter.c > "$work/damage-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>; $source =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
	for my $name (qw(R_PointToAngle R_PointToAngle2)) { $source =~ /(angle_t\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n\n"; }
' reference/chocolate-doom/src/doom/r_main.c > "$work/damage-angle-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_damage_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_DAMAGE_REFERENCE="$work/samples.txt" mehc test -F damage_reference_test.meh
