#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-explosion-source.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(P_KillMobj P_DamageMobj)) { $s =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/p_inter.c > "$work/damage.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+A_Explode\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing A_Explode\n"; print "$1\n";' reference/chocolate-doom/src/doom/p_enemy.c > "$work/explode.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_explosion_source_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_EXPLOSION_SOURCE_REFERENCE="$work/samples.txt" mehc test -F explosion_source_test.meh
