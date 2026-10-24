#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-cast.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl tools/extract-monster-reference.pl "$work"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(typedef struct\s*\{[^{}]*\}\s*castinfo_t;)/s or die "Missing castinfo_t\n"; print "$1\n"; $s =~ /(castinfo_t\s+castorder\[\]\s*=\s*\{.*?\n\};)/s or die "Missing cast order\n"; print "$1\n"; for my $name (qw(F_StartCast F_CastTicker F_CastResponder F_CastPrint)) { $s =~ /((?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/f_finale.c > "$work/cast.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_cast_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
"$work/oracle" names > "$work/names.txt"
MEHDOOM_CAST_REFERENCE="$work/samples.txt" MEHDOOM_CAST_NAME_REFERENCE="$work/names.txt" mehc test -F cast_reference_test.meh
