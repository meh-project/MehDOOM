# MehDOOM

A macOS Meh translation of Chocolate Doom 3.1.1, using a local copy of Gooey
for AppKit windowing and Metal 4 presentation. The intended delivery is silent
DOOM / Ultimate DOOM and DOOM II single-player; audio is deferred.

## Status

Foundation builds and its native lifecycle, canvas and resize checks pass.
This is not yet a playable game. Engine translation,
software rendering, gameplay, menus, save/load and acceptance checks remain.
See [NOTICE.md](NOTICE.md) for pinned source revisions and attribution.

## Build

Requires Apple Silicon, macOS 26, a Metal 4 GPU and SDK, and Meh v0.74.0.

```sh
mehc build
./mehdoom
```

The foundation opens a resizable 960 × 720 application window. Close it or use
Command-Q to quit. No game data is distributed. Keep Steam IWADs outside this
repository. The planned game interface is `./mehdoom -iwad /path/to/DOOM.WAD`,
with `-skill` and game-appropriate `-warp` options.

## Framework checks

```sh
mehc test application_test.meh
mehc test canvas_test.meh
mehc test resize_test.meh
```

These checks create temporary non-activating native windows. Copied framework
tests retain their original layout and native fixtures.
