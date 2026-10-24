#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-actor-motion-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_ExplodeMissile P_XYMovement P_ZMovement)) { $source =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_mobj.c > "$work/actor-motion.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(PIT_CheckLine P_CheckPosition P_TryMove)) { $source =~ /(boolean\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; my $function=$1; $function =~ s/\bP_TryMove\b/P_TryMoveReference/ if $name eq "P_TryMove"; print "$function\n"; }
' reference/chocolate-doom/src/doom/p_map.c > "$work/actor-position.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_LineOpening P_AproxDistance)) { $source =~ /((?:void|fixed_t)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/actor-openings.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_actor_motion_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_ACTOR_MOTION_REFERENCE="$work/samples.txt" mehc test -F actor_motion_test.meh
