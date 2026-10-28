# Building

[Back to the README](../README.md)

## Requirements

- Apple Silicon macOS with Metal 4 support.
- An installed `mehc` compiler; the current build was checked with 0.74.0.
- Your own classic DOOM, Ultimate DOOM or DOOM II IWAD to play the game.

## Build both tools

Run from the repository root:

```sh
mehc build
./doom --help
./wadinspect --help
```

Outputs are `doom` and `wadinspect` in the root directory. The game’s application
name and preferences directory remain MehDOOM; its executable is named `doom`.

## Build only the game

From the repository root:

```sh
cd game
mehc build
./doom --iwad "/path/to/DOOM.WAD"
```

## Build only the viewer

From the repository root:

```sh
cd viewer
mehc build
./wadinspect
```

Omitting the viewer’s IWAD option opens an empty browser where you can choose a
file. Both applications support `--help` and the short IWAD option `-i`.

## Source layout

| Path | Responsibility |
| --- | --- |
| `mehkfile` | Root build of both executables |
| `game/main.meh`, `game/mehkfile` | Game entry point and independent build |
| `viewer/main.meh`, `viewer/mehkfile` | WAD viewer entry point and independent build |
| `engine/` | Platform-independent game simulation, resources and software renderer |
| `app/` | Game menus, controls, settings and presentation |
| `inspector/` | Graphical WAD browser |
| `audio/` | Bounded native playback and source-rate conversion |
| `ogg/`, `vorbis/` | Independent Meh container framing and audio decoding |
| `window/`, `gui/`, `canvaspng/` | Shared local Gooey framework sources |
| `testsupport/`, `tests/`, root `*_test.meh` | Shared fixtures and existing checks |
| `tools/` | Import tools and optional reference checks |
| `docs/` | Player and development documentation |

The child directories contain relative symlinks to the shared modules. This lets
the installed compiler resolve modules and native assets when invoked inside
either directory. There are no copied engine/framework trees or extra module
downloads for either executable.
Build each output through its declared `mehkfile` so its framework settings are
applied consistently.

If the compiler refuses to overwrite a binary made with an older source layout
or a different invocation path, run `mehc build -F` once in that directory.
