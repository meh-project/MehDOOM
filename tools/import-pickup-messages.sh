#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp /tmp/mehdoom-pickup-messages.XXXXXX)
trap 'rm -f "$work"' EXIT
perl -e '
	use strict; use warnings;
	print "\@mod engine\n\n// Messages translated from Chocolate Doom 3.1.1 d_englsh.h.\n// Copyright (C) 1993–1996 Id Software, Inc.; 2005–2014 Simon Howard.\n// Meh translation (2026). GPL-2.0-or-later; see LICENSE.\n// Regenerate with tools/import-pickup-messages.sh.\n// The original HUD font displays these messages in uppercase.\nfn pickupMessage(name:string) string\n{\n";
	my $count=0;
	while (<>) { if (/^#define\s+(GOT\w+)\s+("(?:[^"\\]|\\.)*")/) { print "\tif name == \"$1\" { ret ",uc($2)," }\n"; $count++; } }
	die "Missing pickup messages\n" unless $count==37;
	print "\tret \"\"\n}\n";
' reference/chocolate-doom/src/doom/d_englsh.h > "$work"
mv "$work" engine/pickup_messages.meh
