#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-switch-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(switchlist_t alphSwitchList\[\]\s*=\s*\{.*?\n\};)/s or die "Missing switch list\n"; print "$1\n";
	for my $name (qw(P_InitSwitchList P_StartButton P_ChangeSwitchTexture)) { $source =~ /(void\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_switch.c > "$work/switch.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_switch_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
"$work/oracle" names > "$work/textures.txt"
MEHDOOM_SWITCH_REFERENCE="$work/samples.txt" MEHDOOM_SWITCH_TEXTURE_REFERENCE="$work/textures.txt" mehc test -F switch_reference_test.meh
