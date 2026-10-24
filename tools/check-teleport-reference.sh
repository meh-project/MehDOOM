#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-teleport.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(int\s+EV_Teleport\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing EV_Teleport\n"; print "$1\n";' reference/chocolate-doom/src/doom/p_telept.c > "$work/teleport.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_teleport_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_TELEPORT_REFERENCE="$work/samples.txt" mehc test -F teleport_reference_test.meh
