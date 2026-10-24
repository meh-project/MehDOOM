#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-weapon-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_CheckAmmo A_Punch A_Saw)) {
  $source =~ /((?:boolean|void)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_pspr.c > "$work/weapon-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_weapon_reference.c -o "$work/oracle"
"$work/oracle" ammo > "$work/ammo.txt"
"$work/oracle" melee > "$work/melee.txt"
MEHDOOM_AMMO_REFERENCE="$work/ammo.txt" MEHDOOM_MELEE_REFERENCE="$work/melee.txt" mehc test -F weapon_rules_test.meh
