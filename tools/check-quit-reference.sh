#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-quit.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(quitsounds quitsounds2)) { $s =~ /(int\s+\Q$name\E\s*\[8\]\s*=\s*\{.*?\};)/s or die "Missing $name\n"; print "$1\n"; } $s =~ /(void\s+M_QuitResponse\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing M_QuitResponse\n"; print "$1\n";' reference/chocolate-doom/src/doom/m_menu.c > "$work/quit.inc"
cc -O0 -I "$work" tests/c_quit_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(doom1_endmsg doom2_endmsg)) { $s =~ /(const char \*\Q$name\E\[\]\s*=\s*\{.*?\};)/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/dstrings.c > "$work/endmessages.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(static const char \*M_SelectEndMessage\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing M_SelectEndMessage\n"; print "$1\n"; $s =~ /(void\s+M_QuitDOOM\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing M_QuitDOOM\n"; print "$1\n";' reference/chocolate-doom/src/doom/m_menu.c > "$work/selectmessage.inc"
cc -O0 -I "$work" -I reference/chocolate-doom/src/doom tests/c_quit_messages_reference.c -o "$work/messages"
"$work/messages" > "$work/messages.txt"
MEHDOOM_QUIT_REFERENCE="$work/samples.txt" MEHDOOM_QUIT_MESSAGES_REFERENCE="$work/messages.txt" mehc test -F quit_test.meh
