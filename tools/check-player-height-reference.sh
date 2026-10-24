#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-player-height-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_CalcHeight P_DeathThink)) { $source =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_user.c > "$work/player-height.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_ZMovement\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing P_ZMovement\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/player-z.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_player_height_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_PLAYER_HEIGHT_REFERENCE="$work/samples.txt" mehc test -F player_height_test.meh
