#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${MEHDOOM_TEST_IWAD:?Set MEHDOOM_TEST_IWAD to a classic IWAD}"
work=$(mktemp -d /tmp/mehdoom-music-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
cat > "$work/SDL_endian.h" <<'ENDIAN'
#define SDL_BYTEORDER 1234
#define SDL_BIG_ENDIAN 4321
#define SDL_SwapLE16(x) (x)
#define SDL_SwapLE32(x) (x)
ENDIAN
cc -O0 -I "$work" -I reference/chocolate-doom/src tests/c_music_reference.c reference/chocolate-doom/src/memio.c reference/chocolate-doom/src/mus2mid.c -o "$work/oracle"
perl - "$MEHDOOM_TEST_IWAD" "$work" <<'PERL'
use strict; use warnings;
my ($path,$directory)=@ARGV; open my $file,'<:raw',$path or die $!; local $/; my $data=<$file>;
my ($count,$offset)=unpack('x4V2',$data);
for my $index (0..$count-1) {
	my ($at,$length,$name)=unpack('VVa8',substr($data,$offset+$index*16,16)); $name =~ s/\0.*//s;
	next unless $name =~ /^D_/; my $score=substr($data,$at,$length); next unless substr($score,0,4) eq "MUS\x1a";
	open my $out,'>:raw',"$directory/$name.mus" or die $!; print $out $score; close $out;
}
PERL
for score in "$work"/*.mus; do "$work/oracle" "$score" > "${score%.mus}.mid"; done
MEHDOOM_MUSIC_REFERENCE="$work" mehc test music_reference_test.meh
