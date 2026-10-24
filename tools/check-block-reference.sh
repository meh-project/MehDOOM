#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-block-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(P_UnsetThingPosition P_SetThingPosition P_PathTraverse)) {
  $source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
 }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/block-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_block_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_BLOCK_REFERENCE="$work/samples.txt" mehc test -F blockmap_trace_test.meh
