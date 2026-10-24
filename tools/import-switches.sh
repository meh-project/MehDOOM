#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp /tmp/mehdoom-switches.XXXXXX)
trap 'rm -f "$work"' EXIT
perl -e '
	use strict; use warnings; my @rows;
	while (<>) { push @rows,[$1,$2,$3] if /\{"(SW1\w+)",\s*"(SW2\w+)",\s*(\d)\}/; }
	die "Incomplete switch table\n" unless @rows==40;
	print "\@mod engine\n\n// Switch texture pairs translated from Chocolate Doom 3.1.1 p_switch.c.\n// Copyright (C) 1993–1996 Id Software, Inc.; 2005–2014 Simon Howard.\n// Meh translation (2026). GPL-2.0-or-later; see LICENSE.\n// Regenerate with tools/import-switches.sh.\nfn classicSwitchTextures(tier:int64) []string\n{\n\tout = new([]string)\n";
	for my $tier (1..3) { my @names; for my $row (@rows) { push @names,$row->[0],$row->[1] if $row->[2]==$tier; } print "\tif tier >= $tier\n\t{\n\t\tfor name = [",join(",",map {qq("$_")} @names),"] { append(out,name) }\n\t}\n"; }
	print "\tret out\n}\n";
' reference/chocolate-doom/src/doom/p_switch.c > "$work"
mv "$work" engine/switch_textures.meh
