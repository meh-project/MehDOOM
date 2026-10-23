#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
perl <<'PERL'
use strict; use warnings;
sub read_file { open my $f,'<',$_[0] or die "$!"; local $/; return <$f>; }
my $source=read_file('reference/chocolate-doom/src/doom/info.c');
my $flags=read_file('reference/chocolate-doom/src/doom/p_mobj.h');
my %constants=(FRACUNIT=>65536);
while ($flags =~ /\b(MF_\w+)\s*=\s*(0x[0-9a-f]+|\d+)/gi) { my ($name,$value)=($1,$2); $constants{$name}=index($value,'0x')==0?hex($value):0+$value; }
my @states;
while ($source =~ /\{SPR_(\w+),\s*(\d+),\s*(-?\d+),\s*\{(\w+)\},\s*(S_\w+),\s*0,\s*0\},?\s*\/\/\s*(S_\w+)/g) { push @states,[$1,$2,$3,$4,$5,$6]; }
die "No states\n" unless @states==967;
for my $i (0..$#states) { $constants{$states[$i][5]}=$i; }
sub number {
	my ($text)=@_; $text =~ s/\b([A-Z_]\w*)\b/exists $constants{$1}?$constants{$1}:die "Unknown constant $1\n"/ge;
	die "Invalid numeric expression $text\n" unless $text =~ /^[\da-fx\s|*+\-()]+$/i;
	my $value=eval $text; die $@ if $@; return int($value);
}
my $notice="\@mod engine\n\n// Generated from pinned Chocolate Doom 3.1.1 info.c by tools/import-actors.sh.\n// Copyright (C) 1993–1996 Id Software, Inc.; 2005–2014 Simon Howard.\n// Meh translation (2026). GPL-2.0-or-later; see LICENSE.\n\n";
for my $part (0..1) {
	open my $out,'>',"engine/actor_states$part.meh" or die $!; print $out $notice;
	for my $chunk ($part*16..($part==0?15:30)) {
		print $out "fn actorStates$chunk(catalog:ActorCatalog)\n{\n";
		for my $index ($chunk*32..$chunk*32+31) {
			last if $index>@states-1; my ($sprite,$frame,$tics,$action,$next)=@{$states[$index]}; $action='' if $action eq 'NULL';
			print $out "\tcatalog.addState(\"$states[$index][5]\",\"$sprite\",$frame,$tics,\"$action\",$constants{$next})\n";
		}
		print $out "}\n\n";
	}
}
$source =~ /mobjinfo_t\s+mobjinfo\[NUMMOBJTYPES\]\s*=\s*\{(.*)/s or die 'No types'; my $types=$1; my @types;
while ($types =~ /\{\s*\/\/\s*(MT_\w+)(.*?)\}/sg) { my ($name,$body)=($1,$2); $body =~ s/\/\/[^\n]*//g; my @values=split /,/,$body; s/^\s+|\s+$//g for @values; die "$name fields: ".scalar(@values) unless @values==23; push @types,[$name,\@values]; }
die 'No actor types' unless @types==137;
open my $out,'>','engine/actor_types.meh' or die $!; print $out $notice;
for my $chunk (0..4) {
	print $out "fn actorTypes$chunk(catalog:ActorCatalog)\n{\n";
	for my $index ($chunk*32..$chunk*32+31) {
		last if $index>@types-1; my ($name,$values)=@{$types[$index]};
		my @nums=map { number($values->[$_]) } (0,1,2,3,5,7,8,10,11,12,13,15,16,17,18,19,21,22);
		my @sounds=map { my $s=$values->[$_]; $s =~ s/^sfx_//; $s=($s eq 'None' or $s eq '0')?'':uc($s); '"'.$s.'"' } (4,6,9,14,20);
		print $out "\tcatalog.addType(\"$name\",[".join(',',@nums)."],[".join(',',@sounds)."] )\n";
	}
	print $out "}\n\n";
}
print "Imported ".scalar(@states)." states and ".scalar(@types)." actor types\n";
PERL
