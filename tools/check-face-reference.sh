#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-face-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e '
 use strict; use warnings; my $source=<>;
 for my $name (qw(ST_calcPainOffset ST_updateFaceWidget)) {
  $source =~ /((?:void|int)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n";
  print "$1\n\n";
 }
' reference/chocolate-doom/src/doom/st_stuff.c > "$work/face-reference.inc"
cc -O0 -I "$work" tests/c_face_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_FACE_REFERENCE="$work/samples.txt" mehc test -F face_test.meh
