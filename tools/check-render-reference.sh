#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d /tmp/mehdoom-render-reference.XXXXXX)
trap 'rm -rf "$work"' EXIT
cat > "$work/config.h" <<'CONFIG'
#define HAVE_DECL_STRCASECMP 1
#define HAVE_DECL_STRNCASECMP 1
CONFIG
# Extract the actual functions from the pinned source; the oracle must not
# silently become a second hand-written version of the Meh implementation.
perl -0777 -e '
	use strict; use warnings;
	my $source=<>;
	$source =~ s/^#if 0\n.*?^#endif[^\n]*\n//msg;
	for my $function ("R_PointOnSide", "R_PointToAngle", "R_PointToDist", "R_ScaleFromGlobalAngle", "R_InitTextureMapping") {
		$source =~ /((?:int|angle_t|fixed_t|void)\s+\Q$function\E\s*\(.*?\n\})/s or die "Missing $function\n";
		print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/r_main.c > "$work/render-reference.inc"
perl -0777 -e '
	use strict; use warnings;
	my $source=<>;
	for my $function ("R_DrawColumn", "R_DrawSpan") {
		$source =~ /(void\s+\Q$function\E\s*\(.*?\n\})/s or die "Missing $function\n";
		print "$1\n\n";
	}
' reference/chocolate-doom/src/doom/r_draw.c > "$work/draw-reference.inc"
cc -O0 -fwrapv -I "$work" -I reference/chocolate-doom/src \
	tests/c_render_reference.c -o "$work/oracle"
"$work/oracle" > "$work/samples.txt"
MEHDOOM_RENDER_REFERENCE="$work/samples.txt" mehc test render_reference_test.meh
