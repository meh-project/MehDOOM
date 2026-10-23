#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
cc -O0 -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom \
	tests/c_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_REFERENCE_SAMPLES="$work/samples.txt" mehc test reference_test.meh
