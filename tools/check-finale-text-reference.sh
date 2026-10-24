#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-finale-text.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(void\s+F_TextWrite\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing F_TextWrite\n"; print "$1\n";' reference/chocolate-doom/src/doom/f_finale.c > "$work/finale-text.inc"
cc -O0 -I "$work" tests/c_finale_text_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_FINALE_TEXT_REFERENCE="$work/samples.txt" mehc test -F finale_text_reference_test.meh
