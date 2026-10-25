#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! declare -p MEHDOOM_TEST_IWAD >/dev/null 2>&1; then echo 'Set MEHDOOM_TEST_IWAD to a supplied DOOM or DOOM II IWAD' >&2; exit 1; fi
if [ ! -r "$MEHDOOM_TEST_IWAD" ]; then echo "Cannot read IWAD: $MEHDOOM_TEST_IWAD" >&2; exit 1; fi
for command in cmake cc perl rg mehc; do command -v "$command" >/dev/null || { echo "Missing reference-build tool: $command" >&2; exit 1; }; done
work=$(mktemp -d /tmp/mehdoom-gameplay-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cp -R reference/chocolate-doom "$work/source"
cp tests/c_gameplay_trace.inc "$work/source/src/doom/mehdoom_trace.inc"
perl -0777 -i -pe 'my $n=s/(void G_Ticker \(void\)\s*\{.*?)(\n\})/$1\n#include "mehdoom_trace.inc"$2/s; die "Missing G_Ticker\n" unless $n==1;' "$work/source/src/doom/g_game.c"
# SDL_GetPrefPath would write outside the fixture directory before -config is
# processed. Redirect only this platform path; leave simulation code unchanged.
perl -0777 -i -pe 'my $n=s/M_SetConfigDir\(NULL\)/M_SetConfigDir(getenv("MEHDOOM_REFERENCE_CONFIG"))/g; die "Missing configuration hook\n" unless $n==1;' "$work/source/src/doom/d_main.c"
if ! cmake -S "$work/source" -B "$work/build" -DENABLE_SDL2_MIXER=OFF -DENABLE_SDL2_NET=OFF -DCMAKE_BUILD_TYPE=Debug '-DCMAKE_C_FLAGS=-O0 -fwrapv' > "$work/configure.log" 2>&1; then cat "$work/configure.log" >&2; exit 1; fi
if ! cmake --build "$work/build" --target chocolate-doom -j 4 > "$work/build.log" 2>&1; then cat "$work/build.log" >&2; exit 1; fi
mkdir -p "$work/config" "$work/saves" "$work/traces"
demos="DEMO1 DEMO2 DEMO3"
fourth=$(perl -e 'use strict; use warnings; open my $f,"<:raw",$ARGV[0] or die "$ARGV[0]: $!\n"; read($f,my $h,12)==12 or die "Truncated WAD header\n"; my($magic,$count,$directory)=unpack("a4VV",$h); $magic eq "IWAD" && $count<=1000000 or die "Expected a bounded IWAD directory\n"; seek($f,$directory,0) or die "Invalid WAD directory\n"; my %names; for(1..$count){read($f,my $entry,16)==16 or die "Truncated WAD directory\n"; my $name=substr($entry,8,8); $name=~s/\0.*//s; $names{$name}=1;} print $names{E4M1}&&!$names{MAP01}?"DEMO4":"";' "$MEHDOOM_TEST_IWAD")
if [ -n "$fourth" ]; then demos="$demos $fourth"; fi
if declare -p MEHDOOM_GAMEPLAY_REFERENCE_DEMO >/dev/null 2>&1 && [ -n "$MEHDOOM_GAMEPLAY_REFERENCE_DEMO" ]; then
	case "$MEHDOOM_GAMEPLAY_REFERENCE_DEMO" in DEMO[1-4]) demos="$MEHDOOM_GAMEPLAY_REFERENCE_DEMO" ;; *) echo 'Expected MEHDOOM_GAMEPLAY_REFERENCE_DEMO=DEMO1..DEMO4' >&2; exit 1 ;; esac
fi
for demo in $demos; do
	reference_status=0
	SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy SDL_RENDER_DRIVER=software MEHDOOM_REFERENCE_CONFIG="$work/config/" MEHDOOM_REFERENCE_TRACE="$work/traces/$demo.trace" "$work/build/src/chocolate-doom" -iwad "$MEHDOOM_TEST_IWAD" -timedemo "$demo" -nodraw -noblit -nosound -nogui -config "$work/config/main.cfg" -extraconfig "$work/config/extra.cfg" -savedir "$work/saves" > "$work/$demo.log" 2>&1 || reference_status=$?
	# Chocolate Doom reports timedemo results through I_Error (exit 255).
	if [ "$reference_status" -ne 255 ] || ! rg -q '^timed [0-9]+ gametics in ' "$work/$demo.log" || [ ! -s "$work/traces/$demo.trace" ]; then cat "$work/$demo.log" >&2; exit 1; fi
done
MEHDOOM_GAMEPLAY_REFERENCE_DIR="$work/traces" mehc test -F gameplay_reference_test.meh
