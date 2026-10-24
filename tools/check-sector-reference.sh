#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-sector-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_UnsetThingPosition P_SetThingPosition P_BlockThingsIterator)) {
		$source =~ /((?:void|boolean)\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/sector-blocks.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(boolean\s+P_ChangeSector\s*\(.*?\n\})/s or die "Missing P_ChangeSector\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_map.c > "$work/sector-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_sector_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_SECTOR_REFERENCE="$work/samples.txt" mehc test -F sector_crush_test.meh
