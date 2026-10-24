#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
perl -0777 -e '
	use strict; use warnings;
	my $source=<>;
	print "\@mod engine\n\n// Generated from pinned Chocolate Doom d_englsh.h by tools/import-finales.sh.\n";
	print "// Copyright (C) 1993–1996 Id Software, Inc.; 2005–2014 Simon Howard.\n// Meh translation (2026). GPL-2.0-or-later; see LICENSE.\n\n";
	for my $group (["finaleTexts", qw(E1TEXT E2TEXT E3TEXT E4TEXT C1TEXT C2TEXT C3TEXT C4TEXT C5TEXT C6TEXT)],
		["castNames", qw(CC_ZOMBIE CC_SHOTGUN CC_HEAVY CC_IMP CC_DEMON CC_LOST CC_CACO CC_HELL CC_BARON CC_ARACH CC_PAIN CC_REVEN CC_MANCU CC_ARCH CC_SPIDER CC_CYBER CC_HERO)]) {
		my ($function,@names)=@$group;
		print "fn $function() []string\n{\n\tret [\n";
		for my $name (@names) {
			$source =~ /^#define\s+\Q$name\E\s+((?:[^\n]*\\\n)*[^\n]*)/m or die "Missing $name\n";
			my @parts=($1 =~ /"(?:\\.|[^"\\])*"/g);
			die "Empty $name\n" unless @parts;
			print "\t\t",join(" +\n\t\t",@parts),",\n";
		}
		print "\t]\n}\n\n";
	}
' reference/chocolate-doom/src/doom/d_englsh.h > engine/finale_texts.meh
