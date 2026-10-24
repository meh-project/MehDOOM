#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-light-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(T_LightFlash T_StrobeFlash T_Glow T_FireFlicker)) {
		$source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n";
		print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/p_lights.c > "$work/light-reference.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_light_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_LIGHT_REFERENCE="$work/samples.txt" mehc test light_reference_test.meh
