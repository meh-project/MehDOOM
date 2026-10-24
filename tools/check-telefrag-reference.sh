#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-telefrag-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_UnsetThingPosition P_SetThingPosition P_BlockThingsIterator)) { $source =~ /((?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/blocks.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(PIT_StompThing P_TeleportMove)) { $source =~ /(boolean\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_map.c > "$work/telefrag.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_telefrag_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_TELEFRAG_REFERENCE="$work/samples.txt" mehc test -F telefrag_reference_test.meh
