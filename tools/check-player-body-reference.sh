#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-player-body-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_Thrust P_MovePlayer)) { $source =~ /(void\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_user.c > "$work/player-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_XYMovement\s*\(.*?\n\})/s or die "Missing P_XYMovement\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_mobj.c >> "$work/player-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(boolean\s+P_ThingHeightClip\s*\(.*?\n\})/s or die "Missing P_ThingHeightClip\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_map.c > "$work/height-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(boolean\s+PIT_ChangeSector\s*\(.*?\n\})/s or die "Missing PIT_ChangeSector\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_map.c > "$work/body-sector-reference.inc"
for part in xy size; do
	cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src "tests/c_player_${part}_reference.c" -o "$work/oracle"
	"$work/oracle" > "$work/$part.txt"
done
MEHDOOM_PLAYER_XY_REFERENCE="$work/xy.txt" MEHDOOM_PLAYER_SIZE_REFERENCE="$work/size.txt" mehc test -F player_body_test.meh
