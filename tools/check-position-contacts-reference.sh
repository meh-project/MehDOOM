#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-position-contacts.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(PIT_CheckLine PIT_CheckThing P_CheckPosition)) { $source =~ /(boolean\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_map.c > "$work/position.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_LineOpening P_BlockThingsIterator)) { $source =~ /((?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_maputl.c > "$work/position-services.inc"
# Keep the original touch entry, health-bonus case and common exit verbatim.
# Other pickup quantities are outside this contact-order fixture.
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(void\s+P_TouchSpecialThing\s*\([^;{}]*\)\s*\{.*?)switch \(special->sprite\)/s or die "Missing touch entry\n"; print "$1 switch (special->sprite) {\n";
	$source =~ /(case SPR_BON1:.*?\bbreak;)/s or die "Missing health bonus\n"; print "$1\ndefault: abort();\n}\n";
	$source =~ /(if \(special->flags & MF_COUNTITEM\).*?\n\})/s or die "Missing touch exit\n"; print "$1\n";
' reference/chocolate-doom/src/doom/p_inter.c > "$work/touch-bonus.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src tests/c_position_contacts_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_POSITION_CONTACTS_REFERENCE="$work/samples.txt" mehc test -F position_contacts_test.meh
