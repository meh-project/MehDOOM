#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-quit.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(quitsounds quitsounds2)) { $s =~ /(int\s+\Q$name\E\s*\[8\]\s*=\s*\{.*?\};)/s or die "Missing $name\n"; print "$1\n"; } $s =~ /(void\s+M_QuitResponse\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing M_QuitResponse\n"; print "$1\n";' reference/chocolate-doom/src/doom/m_menu.c > "$work/quit.inc"
cc -O0 -I "$work" tests/c_quit_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_QUIT_REFERENCE="$work/samples.txt" mehc test -F quit_test.meh
