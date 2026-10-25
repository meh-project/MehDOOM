#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-level-completion.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+G_PlayerFinishLevel\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing G_PlayerFinishLevel\n"; print "$1\n";' reference/chocolate-doom/src/doom/g_game.c > "$work/completion.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src tests/c_level_completion_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_LEVEL_COMPLETION_REFERENCE="$work/samples.txt" mehc test -F level_completion_test.meh
