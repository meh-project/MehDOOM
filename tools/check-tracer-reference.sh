#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-tracer.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+A_Tracer\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing A_Tracer\n"; print "$1\n";' reference/chocolate-doom/src/doom/p_enemy.c > "$work/tracer.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+P_SpawnPuff\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_SpawnPuff\n"; print "$1\n";' reference/chocolate-doom/src/doom/p_mobj.c > "$work/puff.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(fixed_t\s+P_AproxDistance\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_AproxDistance\n"; print "$1\n";' reference/chocolate-doom/src/doom/p_maputl.c > "$work/distance.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_tracer_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_TRACER_REFERENCE="$work/samples.txt" mehc test -F tracer_test.meh
