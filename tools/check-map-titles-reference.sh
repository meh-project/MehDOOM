#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-map-titles.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -ne 'if (/^#define HUSTR_(E[1-4]M[1-9])\s+"([^"]+)"/) { print "$1|",uc($2),"\n"; } if (/^#define HUSTR_(\d+)\s+"([^"]+)"/) { printf "MAP%02d|%s\n",$1,uc($2); }' reference/chocolate-doom/src/doom/d_englsh.h > "$work/titles.txt"
MEHDOOM_MAP_TITLES_REFERENCE="$work/titles.txt" mehc test -F map_titles_test.meh
