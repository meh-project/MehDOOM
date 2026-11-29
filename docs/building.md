# Building

[Back to the README](../README.md)

## Requirements

- An installed `mehc` compiler and a C toolchain. The desktop builds were
  checked with `mehc` 0.80.2.
- macOS 26 or later on Apple Silicon for AppKit and Metal 4.
- Linux or FreeBSD 15.1 with SDL 3.2 or later, Cairo and
  FluidSynth 2 development libraries. Use an X11 or Wayland session for the
  graphical applications.
- Windows amd64 with Meh 0.81.2 or later, Clang, and the SDL 3, Cairo and
  FluidSynth development libraries. See [Windows builds](#windows-builds).
- Your own classic DOOM, Ultimate DOOM or DOOM II IWAD to play the game.

Linux ARM64 and x86-64 cross-builds have been verified with `mehc` 0.80.2
snapshots. For x86-64, use a compiler with the fixes verified in the
[Linux x86-64 build and smoke check](verification.md#linux-x86-64-build-and-smoke-check).

On Debian 13, install the Linux development libraries and a General MIDI
SoundFont with:

```sh
sudo apt install clang libsdl3-dev libcairo2-dev libfluidsynth-dev fluid-soundfont-gm
```

On FreeBSD 15.1, install the desktop libraries and General MIDI SoundFont
as root. Use the matching FreeBSD build of the Meh toolchain.

```sh
pkg install sdl3 cairo fluidsynth fluid-soundfont
```

FreeBSD ARM64 builds run with the verification snapshot. The amd64 target
requires a compiler with the fixes tracked in the
[FreeBSD verification record](verification.md#freebsd-desktop-backend).

SDL uses the desktop file chooser for the gallery and WAD inspector. On Linux
and FreeBSD, install your desktop's XDG portal and file chooser backend, or
`zenity`, if file choosers are unavailable. Both programs also accept an
explicit `--iwad` path.

The shared SDL backend for Linux, FreeBSD and Windows uses Cairo for the canvas
and SDL for display, input and audio playback. The inspector supports text entry,
selection and clipboard shortcuts. Gooey's native menu bar, accessibility
integration, custom cursors, file fonts and drag between applications are
macOS features.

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

## Windows builds

Use the MSYS2 UCRT64 shell for the dependencies.

```sh
pacman -S mingw-w64-ucrt-x86_64-{clang,compiler-rt,sdl3,cairo,fluidsynth}
```

Make the COFF libraries available under the names used by Meh. The archives
are copied verbatim into a temporary directory.

```sh
sdk="$MINGW_PREFIX"
imports=$(mktemp -d)
for library in SDL3 cairo fluidsynth; do
  cp "$sdk/lib/lib$library.dll.a" "$imports/$library.lib"
done
cp "$sdk/lib/libucrtbase.a" "$imports/ucrtbase.lib"
cp "$sdk/lib/libmingwex.a" "$imports/mingwex.lib"
cp "$(clang -print-resource-dir)/lib/windows/libclang_rt.builtins-x86_64.a" \
  "$imports/clang_rt.lib"

export LIB="$(cygpath -am "$imports")"
export CCC_OVERRIDE_OPTIONS='#x--target=x86_64-unknown-windows-msvc +--target=x86_64-w64-windows-gnu +-D_UCRT'
mehc build --override -T windows/amd64 --sysroot "$(cygpath -am "$sdk")" --cc clang
```

Meh links PE executables while Clang uses the MinGW headers and UCRT.
Run the same build command in `game` or `viewer` for a standalone build.
The outputs are `doom.exe` and `wadinspect.exe`. Run them from the UCRT64
shell with its DLL directory on `PATH`, or provide the dependency DLLs
alongside the executables. Set `MEHDOOM_SOUNDFONT` to the path of a General
MIDI bank for MIDI playback.

## Release archives

Run `tools/package.sh TARGET` with `mehc` 0.81.2 or later. Each invocation
produces a `mehdoom` archive containing `doom` and a `wadinspect` archive
containing `wadinspect`. The default destination is `dist/` and the version
comes from `git describe`. Override these with `--output-dir` and `--version`.
Each archive includes the guides and a `third-party/` directory with separate
Ogg, Vorbis and canvas notices. Supply your own game WAD and MIDI SoundFont.

```sh
tools/package.sh macos-arm64
tools/package.sh linux-arm64 --sysroot /path/to/static-musl-sdk --linker ld.lld
tools/package.sh freebsd-arm64 --sysroot /path/to/static-freebsd-sdk --linker ld.lld
tools/package.sh windows-amd64 --sysroot "$MINGW_PREFIX"
```

- **macOS ARM64** embeds the Meh runtime and standard library and links to
  Apple's system frameworks. Build on Apple Silicon with the macOS 26 SDK
  or later.
- **Linux ARM64 and x86-64, FreeBSD ARM64 and x86-64** default to static
  executables. The SDK and C toolchain must provide static SDL 3, Cairo,
  FluidSynth, their transitive libraries and the system runtime. The script
  uses `pkg-config --static` to pass include paths and transitive libraries
  to the C driver. For cross-builds it searches the SDK's pkg-config
  directories. Set `PKG_CONFIG_LIBDIR` for a different layout, and use `--cc`
  to select the target's compiler. Use a matching compiler and linker for
  archives built with LTO, or rebuild those archives without LTO. Use SDL
  with linked-in display and audio drivers for static musl desktop builds.
  The script checks the result for an ELF interpreter and shared-library
  dependencies. For distro builds against shared desktop libraries, pass
  `--system-libs`. Those archives have a `-system-libs` suffix, embed both
  Meh libraries and require the desktop libraries on the target machine.
  Linux targets use musl.
- **Windows amd64** embeds both Meh libraries. With the MSYS2 UCRT64 static
  desktop archives, the current Meh PE linker fails on a COFF COMDAT
  selection. The ZIPs include the required UCRT64 desktop DLLs beside each
  executable. The remaining imports are provided by Windows. The script uses
  `llvm-objdump` to follow DLL imports and `zip` to write the archives. On a
  cross-build host pass the UCRT64 tree with `--sysroot` and select Clang
  with `--cc` if necessary. The SDK must include `compiler-rt`.

The Windows ZIPs include the SDK's `share/licenses` directory. Use
`--notices DIR` to provide the notices for your dependency builds under
`third-party/native/`. On other targets this directory is optional.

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
