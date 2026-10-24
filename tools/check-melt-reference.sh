#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-melt-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(wipe_shittyColMajorXform wipe_initMelt wipe_doMelt wipe_exitMelt)) {
		$source =~ /((?:void|int)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n";
		print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/f_wipe.c > "$work/melt-reference.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_melt_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_MELT_REFERENCE="$work/samples.txt" mehc test -F melt_reference_test.meh
