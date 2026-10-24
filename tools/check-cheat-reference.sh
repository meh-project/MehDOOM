#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-cheat-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /(cheatseq_t cheat_mus =.*?cheatseq_t cheat_mypos =[^;]+;)/s or die "Missing cheat sequences\n"; print "$1\n";
	$source =~ /(boolean\s+ST_Responder\s*\(.*?\n\})/s or die "Missing ST_Responder\n"; print "$1\n";
' reference/chocolate-doom/src/doom/st_stuff.c > "$work/cheat-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(P_GiveBody P_GivePower)) {
		$source =~ /(boolean\s+\Q$name\E\s*\(.*?\n\})/s or die "Missing $name\n"; print "$1\n";
	}
' reference/chocolate-doom/src/doom/p_inter.c > "$work/power-reference.inc"
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	$source =~ /musicinfo_t S_music\[\]\s*=\s*\{(.*?)\};/s or die "Missing music table\n";
	my $table=$1; while ($table =~ /MUSIC\((NULL|"[^"]+")\)/g) { my $name=$1; $name =~ s/"//g; print $name eq "NULL" ? "-\n" : uc($name)."\n"; }
' reference/chocolate-doom/src/doom/sounds.c > "$work/music.txt"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_cheat_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_CHEAT_REFERENCE="$work/samples.txt" MEHDOOM_MUSIC_NAMES_REFERENCE="$work/music.txt" mehc test -F cheats_test.meh
