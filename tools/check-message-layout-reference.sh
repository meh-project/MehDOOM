#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-message-layout.XXXXXX)
trap 'rm -rf "$work"' EXIT
perl -0777 -e 'use strict; use warnings; my $s=<>; for my $name (qw(M_StringWidth M_StringHeight M_WriteText)) { $s =~ /((?:int|void)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }' reference/chocolate-doom/src/doom/m_menu.c > "$work/text.inc"
perl -0777 -e 'use strict; use warnings; my $s=<>; $s =~ /(if\s*\(messageToPrint\)\s*\{\s*start = 0;.*?\n\s*return;\n\s*\})/s or die "Missing message drawing block\n"; print "$1\n";' reference/chocolate-doom/src/doom/m_menu.c > "$work/message.inc"
cc -O0 -I "$work" tests/c_message_layout_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
cc -O0 -I reference/chocolate-doom/src/doom tests/c_confirmation_messages_reference.c -o "$work/prompts"
"$work/prompts" > "$work/prompts.txt"
MEHDOOM_MESSAGE_LAYOUT_REFERENCE="$work/samples.txt" MEHDOOM_CONFIRMATION_MESSAGES_REFERENCE="$work/prompts.txt" mehc test -F message_layout_test.meh
