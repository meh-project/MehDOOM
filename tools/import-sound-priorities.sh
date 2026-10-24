#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp /tmp/mehdoom-sound-priorities.XXXXXX)
trap 'rm -f "$work"' EXIT
perl -e '
	use strict; use warnings;
	print "\@mod engine\n\n// Priorities from pinned Chocolate Doom 3.1.1 sounds.c.\n// Copyright (C) 1993–1996 Id Software, Inc.; 2005–2014 Simon Howard.\n// Meh translation (2026). GPL-2.0-or-later; see LICENSE.\n// Regenerate with tools/import-sound-priorities.sh.\nfn SoundPriority(name:string) int64,bool\n{\n";
	my $count=0; while (<>) { if (/^\s*SOUND(?:_LINK)?\("([^"]+)",\s*(\d+)/) { next if $1 eq "none"; print "\tif name == \"",uc($1),"\" { ret $2,true }\n"; $count++; } }
	die "Incomplete sound priorities ($count)\n" unless $count==108; print "\tret 0,false\n}\n";
' reference/chocolate-doom/src/doom/sounds.c > "$work"
mv "$work" engine/sound_priorities.meh
