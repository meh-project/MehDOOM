#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-boss-death.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
perl -0777 -e '
	use strict; use warnings; my $source=<>;
	for my $name (qw(A_Fall CheckBossEnd A_BossDeath A_KeenDie)) { $source =~ /((?:static\s+)?(?:void|boolean)\s+\Q$name\E\s*\([^;{}]*\)\s*\{.*?\n\})/s or die "Missing $name\n"; print "$1\n"; }
' reference/chocolate-doom/src/doom/p_enemy.c > "$work/boss.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src -I reference/chocolate-doom/src/doom tests/c_boss_death_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_BOSS_DEATH_REFERENCE="$work/samples.txt" mehc test -F boss_death_reference_test.meh
