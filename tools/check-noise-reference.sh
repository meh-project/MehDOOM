#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-noise-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_RecursiveSound P_NoiseAlert)) {
		$source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/noise-reference.inc"
cc -O0 -I "$work" tests/c_noise_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_NOISE_REFERENCE="$work/samples.txt" mehc test -F noise_alert_test.meh
