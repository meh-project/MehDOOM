#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-pickup-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(int\s+clipammo\[NUMAMMO\]\s*=\s*\{[^}]+\};)/s or die "Missing clip sizes\n"; print "$1\n";
	for my $name (qw(P_GiveAmmo P_GiveWeapon P_GiveBody P_GiveArmor P_GiveCard P_GivePower P_TouchSpecialThing)) {
		$source =~ /((?:boolean|void)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_inter.c > "$work/pickup-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_pickup_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PICKUP_REFERENCE="$work/samples.txt" mehc test -F pickup_reference_test.meh
