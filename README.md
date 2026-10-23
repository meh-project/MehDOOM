# MehDOOM

A macOS Meh translation of Chocolate Doom 3.1.1, using a local copy of Gooey
for AppKit windowing and Metal 4 presentation. The intended delivery is silent
DOOM / Ultimate DOOM and DOOM II single-player; audio is deferred.

## Status

Foundation builds and its native lifecycle, canvas and resize checks pass.
The checked WAD reader, classic map decoder, fixed-point arithmetic, binary
angles and independent random streams are implemented. All 36 Ultimate DOOM
and 32 DOOM II maps in the supplied classic IWADs decode successfully; 17,210
arithmetic, random and table samples match the pinned C reference.
This is not yet a playable game. Thinkers, software rendering, gameplay, menus,
save/load and acceptance checks remain.
See [NOTICE.md](NOTICE.md) for pinned source revisions and attribution.

## Build

Requires Apple Silicon, macOS 26, a Metal 4 GPU and SDK, and Meh v0.74.0.

```sh
mehc build
./mehdoom -iwad "/path/to/DOOM.WAD" --check
```

`--check` validates the selected map headlessly. Without it, the foundation
opens a resizable 960 × 720 window; rendering is not yet implemented. Close it
or use Command-Q to quit. Options include `-skill 1..5`, `-warp EPISODE MAP`
for DOOM and `-warp MAP` for DOOM II. Unsupported options fail explicitly.
No game data is distributed. Keep Steam IWADs outside this repository.

## Framework checks

```sh
mehc test application_test.meh
mehc test canvas_test.meh
mehc test resize_test.meh
```

These checks create temporary non-activating native windows. Copied framework
tests retain their original layout and native fixtures.

Headless engine checks:

```sh
mehc test primitives_test.meh
mehc test options_test.meh
mehc test wad_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test wad_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test wad_test.meh
bash tools/check-reference.sh
```

The reference check requires the pinned Chocolate Doom source at
`reference/chocolate-doom/`. It compiles an independent test oracle in `/tmp`
and cleans it up afterwards. The game does not link the C engine. Literal
lookup tables are reproducible with `bash tools/import-tables.sh`; initialisers
are split into small chunks to accommodate the installed ARM64 compiler.
