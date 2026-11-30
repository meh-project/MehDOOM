# Verification records

This page records programmatic acceptance and historical investigations.
Each result states its scope; compatibility with every historical bug is not
required.

Use [the development guide](development.md) for routine validation. Add or extend
checks for real behaviour and reported bugs; a new reference harness is not the
default. Map compatibility takes priority over correcting a map-dependent quirk.

## Source baseline

A full file comparison against the upstream archive for pinned commit
`410d96855b5df5410ff591a90efeafa889119224` found no differences in the local
Chocolate Doom source copy. That copy has no independent Git metadata, so its
revision is verified by content rather than a parent repository's Git HEAD.
The temporary download was removed after comparison. No IWAD files are tracked.

## Linux desktop backend (28 November 2026)

Both executables cross-build for Debian 13 ARM64 with `mehc` 0.80.2. A QEMU
Linux guest with SDL's dummy video and audio drivers opened the WAD gallery,
the inspector and Freedoom Phase 2 MAP01. The smoke check exercised inspector
search input, canvas drawing and capture, frame events, quit and streamed
Vorbis. The map launched with FluidSynth and a General MIDI SoundFont.
File chooser integration and presentation on X11 and Wayland were outside
this headless check.

Explicitly initialising optional session, texture and wall references fixed
startup, inspector filtering and rendering crashes with the installed
compiler. The room and untextured-wall checks pass. A separate portal
assertion for an opaque masked-wall pixel still fails.

The original x86-64 compiler rejected the existing `SpriteFrame` map.
Changing the map value to a class in a disposable build reached a second
compiler limitation in the Vorbis worker's coroutine arguments.

### Linux x86-64 compiler retest

A newer `mehc v0.80.2-dirty` binary (SHA-256 prefix `303b08c68596`) built
both standalone reproductions. In an x86-64 Linux guest, the struct-valued
map printed `TEST` and the coroutine printed `42` after taking ownership
of the moved class instance. Both exited successfully.

Cross-builds of `fa9687d` from macOS ARM64 using a Debian 13 x86-64 sysroot
hit the following diagnostics.

- The default build fails while generating the shared standard library.
  The compiler reports `checked coroutine entries require supported frame
  contracts` for `nativeasm.$method.armSource.readSource`, with
  `unsupported mixed address/callback expression`.
- With `--static-stdlib`, the game reaches a cancellation-lowering error
  on the path `Renderer.renderWorld → Renderer cleanup → Map cleanup →
  mapRelease`. Adding `--static-runtime` reports the same error.
- The independent inspector build with `--static-stdlib` reports
  `native collection iteration currently requires supported hosted lists`.

### Linux x86-64 build and smoke check

Compiler snapshot `mehc v0.80.2-dirty` (SHA-256 prefix `4725af5dd022`)
builds all three later standalone reproductions. The ARM64 assembler
callback, suspending nested record assignment and string rune loop all
run successfully in an x86-64 Linux guest.

Both executables cross-build from macOS against a Debian 13 x86-64 sysroot
with the default shared providers and with the providers embedded. In QEMU
with SDL's dummy video and audio drivers, both build configurations passed
the two help commands and map validation, opened the WAD gallery and
inspector, and ran Freedoom Phase 2 MAP01. A separate smoke test passed
inspector search input, single-line validation, canvas drawing and capture,
frame events, quit handling and streamed Vorbis playback. Desktop file
choosers and presentation on X11 and Wayland remain unverified.

## FreeBSD desktop backend

Dedicated UTM QEMU guests used FreeBSD 15.1-RELEASE-p7. The ARM64 guest
used hardware virtualisation and the amd64 guest used emulation. Both
guests installed SDL 3.4.16, Cairo 1.18.2, FluidSynth 2.6.1 and
fluid-soundfont 3.1. Tests used the `doom-freedoom` package and the
repository's Vorbis fixtures.

### ARM64

The native Meh development compiler (SHA-256 prefix `3396ab308627`) and its
matching providers passed these builds and checks from a clean source copy.

```sh
mehc build
(cd game && mehc build)
(cd viewer && mehc build)
./doom --help
./wadinspect --help
iwad=/usr/local/share/doom/freedoom/freedoom2.wad
./doom --check --iwad "$iwad" --warp 1
MEHDOOM_TEST_IWAD="$iwad" mehc test inspector_test.meh
mehc test settings_test.meh
```

With `SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy MEHPROCS=2`, the
gallery rendered and quit cleanly and MAP01 presented at least 30 frames.
A separate SDL smoke program checked inspector text input, canvas capture,
frame events, quit handling, FluidSynth MIDI and streamed Vorbis. The
packaged SoundFont was discovered without an override. The current FreeBSD
runtime reports one worker by default, so the Vorbis check set `MEHPROCS=2`.
The gallery fixture used a `doom2.wad` symlink to Freedoom Phase 2 because
the catalogue identifies classic WADs by their conventional filenames.

For X11, install `xorg-vfbserver openbox xdotool xwininfo xwd zenity dejavu`
on the guest and start the session with the following commands.

```sh
export DISPLAY=:94 SDL_VIDEO_DRIVER=x11 SDL_AUDIO_DRIVER=dummy
export SDL_RENDER_DRIVER=software SDL_FILE_DIALOG_DRIVER=zenity
Xvfb "$DISPLAY" -screen 0 1600x1200x24 -nolisten tcp &
sleep 2
openbox &
```

The gallery and game mapped and rendered. The Zenity folder picker saved
the selected directory under `XDG_CONFIG_HOME`, and Enter launched the
selected IWAD. The inspector opened Freedoom through Zenity, resized to
1024 × 680, filtered to TITLEPIC from keyboard input and exported a
320 × 200 RGBA PNG using the Zenity save dialog. The automated Open and
Export checks used separate inspector launches after an extra Open
dialog appeared when the first chooser returned.

### amd64

Package installation and the serial/SSH setup passed. The available Meh
snapshot (SHA-256 prefix `4725af5dd022`) could not bootstrap the native amd64
compiler. It rejected coroutine cancellation lowering on
`compilerPath → canonicalPath → os.Realpath`. A project cross-build with
the guest's package headers and libraries failed in the same lowering
phase on `Application.init → windowOpen`, with both shared and embedded
providers.

The application failure reproduces without SDL libraries or game data.
From `tests/compiler/freebsd_window_open`, use the matching FreeBSD sysroot
plugin and run:

```sh
mehc build main.meh -T freebsd/x86_64
```

The compiler reports `coroutine owned frames and deferred cleanup require
cancellation lowering` at the assignment of the C function's two results.
With `-T freebsd/arm64`, the same reproducer compiled and printed `42` in
the ARM64 guest. Native amd64 builds and desktop acceptance remain pending.

After the SDL source move, macOS ARM64 rebuilt both root and standalone
executables and Linux ARM64 and x86-64 rebuilt both root executables
against Alpine musl sysroots.

## Windows amd64 feasibility (29 November 2026)

The shared SDL backend is the candidate for Windows. MSYS2 UCRT64 provides
all three dependencies. [SDL 3](https://packages.msys2.org/packages/mingw-w64-ucrt-x86_64-sdl3),
[Cairo](https://packages.msys2.org/packages/mingw-w64-ucrt-x86_64-cairo)
and [FluidSynth](https://packages.msys2.org/packages/mingw-w64-ucrt-x86_64-fluidsynth).

In a disposable copy, the Windows target bindings selected the shared C files
and used `%APPDATA%\MehDOOM` for preferences. With `mehc v0.81.0`
(SHA-256 prefix `ded282f6f9f5`), the root and
standalone builds failed at `window.Application.init → windowOpen`.
The compiler rejected coroutine cancellation lowering at the native call's
two-result assignment. Embedding the Meh runtime and standard library
produced the same error. Compilation stopped before SDL dependency
resolution.

The existing [window constructor reproducer](../tests/compiler/freebsd_window_open/main.meh)
fails the same way with `mehc build main.meh -T windows/amd64`.
A scalar `int64 → int64` C call cross-linked a Windows PE executable.
Removing coroutine use from the constructor reproducer reached native
compilation, where the Windows build did not supply `meh_bridge.h`. A
hand-written declaration for the bridge result advanced the probe to
`unsupported Win64 ABI signature`. Separate probes isolated the same
diagnostic for one `string` argument with a scalar result and one scalar
argument with a `(value, error)` result.

The 0.81.0 port attempt stopped at the Win64 C bridge, including the path
for native calls with coroutines enabled.

### Meh 0.81.2 retest

The installed `mehc v0.81.2` (SHA-256 prefix `27bc83f15a82`) built the
window constructor probe and both smaller Win64 bridge probes. The
constructor printed `42` under CrossOver with coroutine use enabled.

Both Windows amd64 executables cross-built from the repository root and
their standalone directories with Clang and the MSYS2 UCRT64 libraries.
The commands and COFF archive names are in the [Windows build guide](building.md#windows-builds).
The two help commands and `doom.exe --check --iwad doom2.wad --warp 1`
passed under CrossOver with Freedoom Phase 2 0.13.0. MAP01 reported
1,189 vertices, 1,274 lines, 211 sectors and 200 things.

With dummy audio, the inspector smoke programme passed text input,
canvas capture, frame events, quit, FluidSynth MIDI and Vorbis on both the
SDL dummy and Windows video drivers. It used the FluidR3 GM bank through
`MEHDOOM_SOUNDFONT` and set `MEHPROCS=2` for the streaming check.
The gallery, MAP01 and inspector also mapped visible windows under
CrossOver. The inspector resized and all three windows closed through the
window manager. The first MAP01 close timed out with a 12-second wait and
the 142 MB SoundFont configured. It passed with a 50-second wait, and
without a SoundFont it passed within the original wait. A separate test
also closed the audio output with MIDI active. Native Windows testing
remains pending.

The macOS ARM64 and Linux ARM64 and x86-64 root builds passed again after
adding the Windows bindings.

### Static Windows link probe

With Meh 0.81.2, static linking of the UCRT64 desktop archives reaches a
compiler-rt object that the Meh PE linker rejects. The same error occurs
without any desktop libraries in `tests/compiler/windows_static_comdat`.
After staging the COFF archives and setting `LIB` and
`CCC_OVERRIDE_OPTIONS` as in [Windows builds](building.md#windows-builds), run:

```sh
mehc build --override -T windows/amd64 --static-runtime --static-stdlib \
  --sysroot "$sdk" --cc clang tests/compiler/windows_static_comdat/main.meh
```

The linker reports `unsupported COMDAT selection in .xdata$__udivmodti4`
from `clang_rt.lib(udivmodti4.c.obj)`. `llvm-readobj --symbols` reports
selection `Any (0x2)` for the unwind section. The matching executable
section `.text$__udivmodti4` lacks the COFF `IMAGE_SCN_LNK_COMDAT` flag.
LLVM LLD accepts the same archive member. A working Meh link should
produce a programme that prints `21`.

In a disposable Meh source snapshot, associating these unwind sections
with the matching executable section let the probe link and print `21`
under CrossOver. The snapshot still rejected the full game at
`Application.init → windowOpen` during coroutine cancellation lowering.
Retest the linker change on the Meh sources corresponding to 0.81.2 or
later before attempting the static desktop link again.

## Linux x86-64 release archives

Meh 0.81.2 built both the system-library and fully static archive pairs.
The static SDK used Alpine musl, Clang and LLD, with SDL 3.2.26, Cairo
1.18.4, Pixman 0.46.4, Brotli and FluidSynth 2.5.1 built as compatible
static archives. SDL's X11 video driver was linked in. The script resolved
the libraries through the target's pkg-config metadata.

Both extracted static executables had no ELF interpreter or `DT_NEEDED`
entries. In a QEMU x86-64 Linux guest with no shared libraries, `doom`
validated Freedoom Phase 2 MAP01 and `wadinspect --help` exited successfully.
The system-library archives passed the same checks in a guest with Alpine's
shared libraries installed. These checks did not open a desktop window.

## WAD gallery (30 October 2026)

No-argument launch now opens a separate 1100 × 760 launcher window. Choosing a
card closes it and opens the regular game window, using that IWAD’s fullscreen
preference. In-game menus retain their existing entries.

Catalogue acceptance against the local Ultimate DOOM rerelease directory finds
exactly DOOM and DOOM II, retains both 560 × 200 title images, and excludes
expansion and resource WADs. A 625 MB sparse resource fixture requires exactly
28 bytes for its header/directory inspection. Catalogue, option and launcher
preference checks pass, including malformed directories, unavailable folders,
missing artwork and escaped/Unicode paths.

Native gallery checks pass 33 assertions: actual folder-picker cancellation,
responsive navigation and resizing, three separate launcher/game lifecycles,
a fullscreen game launch, streamed soundtrack discovery/shutdown, main-thread
execution, mouse release, selection failure recovery, and IWAD-specific settings
and save paths. Missing title artwork still permits New Game episode selection.
Root builds of both tools and the independent game build pass. Focused existing
options, settings, menu, WAD, soundtrack resolver and atomic-save checks pass;
explicit headless checks retain their validation and exit codes.

The existing native `testTitlePresentation` passes 12 of 13 assertions with the
rerelease DOOM WAD. Its initial-pistol pixel assertion fails identically on an
isolated copy of the pre-gallery application code. This is a pre-existing
verification issue, tracked in `TODO.md`; it does not establish a gallery defect.

## Current desktop checks

### Audio recovery and playback

User playtesting confirms fullscreen return and E1M1 secrets. Later repeated
switching and a move to E1M2 lost music and effects without a terminal error;
relaunching restored them. A stopped-engine reproduction now recovers before
playback. The existing audio transition check performs three stop/resume cycles
per track across INTRO, E1M1, E1M2 and E1M1, then verifies non-silent rendered
output. Subsequent real-play audio feedback appears below.

Further chainsaw investigation found correct WAD samples and resampling, but
live playback restarted the native player clock on every attack. Captured output
contained long silent cuts: the longest measured gap fell from 73.8 ms to 10.6 ms
after replacing buffers without stopping that clock. The fixed path retains the
original 44.1 kHz PCM conversion. Engine recovery resets stale player timelines
only when the shared engine actually restarts.

Native audio checks cover continuing player clocks, explicit stops, stale
completion callbacks, and non-silent output after map-track and resume cycles.
Transient backend failures now retry valid effects and music rather than marking
them permanently unusable; missing or malformed assets remain isolated. Recovery
and bounded error reporting pass fault-injection checks. Temporary diagnostic
captures and drivers were removed. Subsequent chainsaw playback findings appear
below.

A subsequent live title/demo run hung during audio shutdown. Two runs reproduced
sequencer disposal waiting in AudioToolbox's hardware-stop path while its render
callback remained active. Shutdown now stops the sequencer and shared audio
engine before releasing the sequencer. The same native check then completed and
closed cleanly: 7.578 seconds, 47 recorded gameplay ticks, 87 presentations and
one recorded effect at 426 × 200, FoV 105, with a menu overlay and live audio.
The DOOM II audio transition check also passes its four track selections and
three stop/resume cycles per track with non-silent output checks.
The full existing native audio file passes (the optional C-reference trace is
skipped without its fixture). DOOM II's live quit check closes in 1.515 seconds
after one farewell and 210 frame events, without advancing gameplay. Root and
independent game builds both pass with this teardown change.

The user subsequently reported corrupted instruments after loading E1M3, also
affecting a fresh E1M1 start while menu music sounded correct. A muted live
capture reproduced a menu-to-level failure: creating a new sequencer attached
its score to the engine, but releasing the old sequencer cleared that attachment.
The replacement still reported that it was playing. Native track replacement
now restores the replacement score's attachment after the old sequencer is
released. The existing playback check now rejects a detached replacement; it
failed before the fix and passes afterwards.

E1M3's captured peak after the menu changed from −60.5 dB to −19.3 dB, matching
the direct-start peak. All 46 Ultimate DOOM music conversions match the pinned C
converter, and the existing audio suite passes. Earlier non-silent mixed-output
checks could pass on effects or residual output; they did not establish correct
music playback. The user subsequently confirmed that music returned, while
chainsaw attacks remained wrong and idle playback sounded correct. Temporary
capture drivers are removed after investigation.

A separate offline reproduction found that the system synth's Reset All
Controllers command leaves channel volume unchanged. A channel muted by one
score could therefore stay silent in the next score. Track resets now explicitly
restore MIDI channel volume 100, matching the reference's default. The existing
synth playback check seeds a muted channel before resetting; it failed before
the fix and passes with the explicit volume reset.
The same check also reproduces inherited hard-left panning. Track resets now
restore centre pan (64); rendered stereo balance fails before that change and
passes afterwards. These controller checks use offline rendering, without
audible diagnostics.

The user confirmed that a direct WAD loop restarting DSSAWFUL every four ticks
sounds correct. A longer live capture then exposed silent cuts late in each
attack, even after the earlier player-clock fix. Per-voice playback now uses
continuous PCM source nodes, replacing the source at a render boundary rather
than interrupting a prefetched player queue. Decoding, channel selection, native
volume/pan and music playback retain their existing paths. The render callback
uses atomic publication, never waits or allocates, and reads buffers retained
until the engine stops.

Muted hardware-rate captures compare the first 4,500 samples (102 ms) of each
attack against the original waveform. Correlation improved from approximately
0.94–0.98 to 0.99997 across 24 retriggers, with the inserted cuts removed from
those segments. The existing audio suite passes, including effect positioning,
channel reuse, natural completion, explicit stops and music recovery. No new
permanent capture harness was added. At this stage, normal-play confirmation of
the chainsaw fix was still outstanding.

The user then reported that attacks sounded too fast, including after fully
relaunching `./doom`. A trace through the actual preview/frame gameplay path
selects DSSAWFUL once every four ticks: 26 attack sounds in 105 simulation ticks
over three seconds. A real-time muted capture also exercises music loading,
effect channel selection and positional updates. This exposed another live
render stall: mixer capture stopped after 0.2 seconds at the menu-to-level
music transition, and engine shutdown waited in the hardware-stop path.

Music now keeps one sequencer attached for the engine's lifetime. Reloads remove
old note tracks and tempo events, without replacing sequencers or manually
reattaching their raw sequence handles. Tempo events are deleted with the native
iterator because tempo-track length can be unbounded. The existing playback
check verifies that tracks do not accumulate and that an old 60 BPM tempo does
not replace the new score's default 120 BPM.

The combined capture then completes with 3.2 seconds of audio and clean
shutdown. Twenty-four attack segments match the original 11,025 Hz sample at
normal speed; measured repeat rate is approximately 8.73 Hz, against the
reference's 8.75 Hz. The existing audio suite passes. Temporary diagnostics are
removed.

The user subsequently compared the sounds with videos and confirmed that they
are correct in normal play, resolving the reported music and chainsaw playback
issues. A subsequent measured fullscreen resume check appears below. Campaign
acceptance uses programmatic checks, as requested by the user.

### Desktop timing and lifecycle

On 25 October 2026, the current build passed these existing checks with normal
desktop permissions. Earlier Cocoa/display-link failures in the sandbox did not
reproduce with that access.

| Check | Result and scope |
| --- | --- |
| DOOM II MAP01 gameplay | 350 simulation ticks in 10.029 seconds (34.90 Hz), with Metal presentation, music and effects |
| DOOM II MAP08 gameplay | 2,100 ticks in 60.031 seconds (34.98 Hz), 2,098 presentations and 434 effect starts; maximum event work 55.04 ms at 320 × 200 with live music/effects |
| MAP08 with current audio backend | 350 ticks in 10.002 seconds (34.99 Hz), 350 presentations and 17 effect starts; maximum event work 22.91 ms at 320 × 200; non-silent audio measured before a final speaker mute |
| Wide full-height MAP29 gameplay | 1,049 ticks in 30.015 seconds (34.95 Hz), 1,043 presentations and 430 effect starts; maximum event work 85.14 ms at 426 × 200, FoV 105, with live music/effects |
| Widescreen/full-height view | Native resizing, centred menus, FoV changes and the status-bar menu toggle pass |
| DOOM II quit | Current build: one farewell, 207 frame events and clean native shutdown in 1.508 seconds; no gameplay ticks or retained mouse capture |
| Ultimate DOOM title-to-demo | Reaches live recorded gameplay with music/effects and a menu overlay at widescreen/FoV settings |
| Fullscreen application switching | Five actual Finder/return cycles, including E1M2 after changing maps; each measured second advances 35 ticks with separate non-silent music/effect output; pointer capture waits for a click |
| Minimise and restore | Actual native window minimisation suspends frame scheduling and releases pointer capture; restoring re-enables scheduling without recapturing |

Application activation now restores gameplay independently of window-key events,
and focus changes clear stale frame wakes. Existing pointer lifecycle and frame
scheduling checks pass. Earlier fullscreen reproductions checked audio
eligibility only. The latest check separately meters music and an effect voice
before a final speaker mute, and waits for native Space activation and screen
melts to finish before measuring gameplay. Seven measurements cover baseline
play, four returns on E1M1, entry to E1M2 and a return there. The temporary driver
was removed without adding a permanent harness.

These are smoke checks, not complete campaign playthroughs or all-map/input
acceptance. The earlier detailed native profiles remain below as historical
records.

The current-audio MAP08 check reused the existing native runtime profile with a
temporary final mute and upstream audio meter. Music and effects were processed
without audible diagnostic output. The temporary driver was removed; no new
permanent performance harness was added.

The wide MAP29 measurement reused a temporary copy of the existing native runtime
profile with widescreen enabled, the status bar disabled and a 960 × 540 window.
It checked the active width, view height and FoV before measuring. The temporary
file was removed afterwards; no permanent harness was added.

## Current headless integration checks

After the menu, audio and boss-cube fixes, a combined pass of ten existing test
files completed without failures:

| Area | Existing files |
| --- | --- |
| Launch and controls | `options_test.meh`, `settings_test.meh`, `input_test.meh` |
| Simulation | `combat_test.meh`, `actors_test.meh`, `floors_test.meh`, `ceilings_test.meh` |
| Saved worlds | `save_test.meh` |
| Menus | `menu_test.meh`, `shortcuts_test.meh` |

This pass uses synthetic fixtures. IWAD-dependent cases skip without their
environment variables; real-WAD and desktop results are recorded separately.

## Current campaign presentation checks

User playtesting has continued through further maps and the rocket launcher
pickup, with no new gameplay problems reported. Resume Game used the small HUD
font beside larger menu artwork; it now draws doubled glyphs at the same row
position. The actual Ultimate DOOM menu was rendered and visually inspected,
and the existing real-WAD menu selection check passes. Both game builds pass.

Rerelease HELP1 is 560 × 200, with classic instructions in its central 320
pixels. Help now draws that content at native size instead of shrinking the
surrounding widescreen scenery into 320 pixels. The real-WAD menu check compares
the displayed instructions pixel-for-pixel; it passes for Ultimate DOOM and
DOOM II.

After the fullscreen and weapon-input changes on 25 October 2026, the existing
IWAD transition and finale checks passed with both supplied games:

| Check | Scope |
| --- | --- |
| Ultimate DOOM transitions | E1M1 exit, intermission, melt and fresh E1M2 gameplay state; four assertions |
| DOOM II transitions | MAP06 exit, intermission, story, melt and fresh MAP07 gameplay state; six assertions |
| Ultimate DOOM finales | All four episode endings load their story backgrounds, artwork and music |
| DOOM II finales | Six story routes load their assets; all 17 cast members animate, attack and die with valid sprites and effects |

These checks drive the application state directly and render in memory. They
prove the listed presentation flows, rather than map navigation, native audio
output or complete campaign playthroughs. No new test harness was added.

The current Ultimate DOOM save-menu integration check also passes all eighteen
assertions: inventory and automap restoration, loading from the title, gameplay
flag retention, empty-slot and access-error feedback, direct startup loading,
saved pitch respecting free look, failed-write preservation and recovery from a
malformed save.
It uses temporary slots and leaves Application Support saves untouched.

## Recorded map-completion routes

### Ultimate DOOM

All nine Ultimate DOOM episode-one maps now complete recorded UV Max routes
from their normal starts. The existing demo decoder and simulation consume the
recordings without prepared keys, cleared monsters or repositioned players.
Software rendering samples the moving player's view once per game second and
at the exit: 36,413 gameplay ticks and 1,043 rendered views in total.

Both supplied IWAD variants pass with identical exit times, health, kill and
secret counts: classic Ultimate DOOM (`c4fe9fd920207691a9f493668e0a2083`) and the
rerelease (`3b37188f6337f15718b617c16e6e7a9c`). Their map data is not universally
identical; the E1M4 sector difference does not prevent this route's completion.

The public recordings below come from the DSDA archive. Recordings and downloaded
archives remain outside Git. The optional `testIWADRecordedMapRoutes` check uses
a manifest of local LMP paths; see the development guide for its command.

| Map | Recording author and download | Gameplay ticks | Rendered views |
| --- | --- | --- | --- |
| E1M1 | [Jonathan Rimmer](https://dsdarchive.com/files/demos/doom/28791/e1m1-029.zip) | 1,044 | 30 |
| E1M2 | [Vile](https://dsdarchive.com/files/demos/doom/29040/e1m2-138.zip) | 3,454 | 99 |
| E1M3 | [Vile](https://dsdarchive.com/files/demos/doom/29273/e1m3-224.zip) | 5,063 | 145 |
| E1M4 | [Vile](https://dsdarchive.com/files/demos/doom/29504/e1m4-131.zip) | 3,215 | 92 |
| E1M5 | [Tatsurd-cacocaco](https://dsdarchive.com/files/demos/doom/29708/e1m5-222.zip) | 4,983 | 143 |
| E1M6 | [Tatsurd-cacocaco](https://dsdarchive.com/files/demos/doom/29873/e1m6-305.zip) | 6,508 | 186 |
| E1M7 | [Ocelot](https://dsdarchive.com/files/demos/doom/30018/e1m7-224.zip) | 5,072 | 145 |
| E1M8 | [Adam Hegyi](https://dsdarchive.com/files/demos/doom/30184/e1m8-110.zip) | 2,471 | 71 |
| E1M9 | [Tatsurd-cacocaco](https://dsdarchive.com/files/demos/doom/30311/e1m9-211.zip) | 4,603 | 132 |

These are complete individual-map routes, including the boss ending and secret
map. They do not prove continuous whole-campaign play, native input/audio or the
DOOM II routes. Further episode coverage appears below.

Further route checks exposed a rendering abort in E4M8: one-sided segment 1812
has an explicitly absent middle texture. The renderer now follows the reference
by leaving that middle undrawn while retaining floor/ceiling coverage and solid
sprite occlusion. A focused room fixture failed before the change and passes
afterwards, including bottom-unpegged walls. The existing renderer file passes.
The [E4M8 completion recording](https://dsdarchive.com/files/demos/doom/38523/u4m8-156.zip)
then reaches its exit in 4,082 ticks with 117 sampled views; E4M9 also completes.
Root and independent game builds pass with the fix.

The same check also completes all nine maps in each of episodes two, three and
four, using the classic IWAD. Together with episode one, all 36 individual maps
reach their exits from normal starts with sampled rendering. These checks do not
establish continuous campaign completion or all rerelease map variants.

[E3M4's completing route by Radek Pecka](https://dsdarchive.com/files/demos/doom/36980/e3m4-416.zip)
takes 8,979 ticks with 257 sampled views, finishing at 100 health with 140/140
kills and 4/4 secrets. Earlier recordings diverge as described below; no engine
change was needed to complete this route.

The [E3M4 recording by Xit Vono](https://dsdarchive.com/files/demos/doom/81638/e3m4-328.zip)
completes in the pinned C reference but diverges in Meh. Temporary diagnostics
locate the first difference at tic 1,934: a moving sector's height check in C
runs projectile contacts against an already overlapping pickup, cancelling a
Lost Soul's newly started charge. Its subsequent chase consumes three extra
gameplay random draws. Meh's height check does not run projectile contacts.
This identifies a replay compatibility limitation; the alternate route above
verifies E3M4 progression. No engine change was made to reproduce that side
effect; exact historical demo synchronisation remains deferred. Temporary
diagnostics and the external-trace experiment were removed.

The changed rerelease maps E2M4 and E4M7 also complete their classic recordings,
with the same exit statistics as the classic IWAD. E4M1's classic recording does
not complete on the rerelease in either engine; it cannot validate that variant.

The existing campaign runtime check subsequently passes all 36 rerelease maps
on skills three and five: 25,200 scripted ticks, 72 save/load continuations and
42 encountered sound resources. Its 73 assertions cover simulation, sampled
world/weapon/HUD rendering, music decoding and deterministic reloads. This uses
an invulnerable scripted player; it does not establish normal route completion.

### DOOM II

DOOM II route checks identified a separate charge collision bug in MAP09.
Pain-elemental souls retain their spawn animation during flight, so they can
enter a walking action while still charging. That path used ordinary blocking
checks and omitted impact damage. Walking steps now resolve charge contacts.
A focused two-soul fixture failed both damage and charge-stop assertions before
the fix and passes afterwards; the existing death-burst save continuation also
passes. Optional C spawn-reference checks require their separate fixtures and
were not run in this invocation.

In the MAP09 recording, the impact victim's health and momentum now match C at
the first divergence. The recording still diverges: nested state actions in C
overwrite the outer movement's shared collision results, affecting the attacking
soul's later movement and random draws. Those shared scratch-variable effects
are not reproduced. This recording is not evidence of completed MAP09 play.

After the fix, a full 32-map replay pass completes 29 recordings. An
[alternate MAP23 recording by Method](https://dsdarchive.com/files/demos/doom2/33197/lv23-211.zip)
also completes, with 106/106 kills and 2/2 secrets. The combined coverage is
30/32 individual maps: MAP01–08, MAP10–19 and MAP21–32. These runs total 167,050
gameplay ticks and 4,786 sampled views, using classic DOOM II
(`25e1459ca71d321525f84628f45ca8cd`). Root and independent game builds pass.

Recordings come from the [DSDA DOOM II UV Max leaderboards](https://dsdarchive.com/wads/doom2/leaderboard?category=UV+Max).
Downloads remain outside Git. These normal-start individual-map runs include
both secret maps and the Icon of Sin ending; they do not prove a continuous
inventory-carrying campaign or native input/audio.

The remaining original recordings were compared against the pinned C engine:

- [MAP20, Tatsurd-cacocaco](https://dsdarchive.com/files/demos/doom2/32813/lv20-242.zip):
  first divergence at tic 2,633. C's sector-height check cancels a charge against
  a nearby ammunition pickup, as in E3M4.
- [MAP23, Radek Pecka](https://dsdarchive.com/files/demos/doom2/33196/lv23-208.zip):
  first divergence at tic 1,365 is fire height. Correcting only the known
  arch-vile X-for-Y spawn typo in a temporary C clone removes that difference;
  the next divergence, at tic 2,351, is the nested charge/movement result seen in
  MAP09. The original reference copy remains unmodified.

Further MAP09 and MAP20 recordings also fail to finish in Meh; their first
differences have not been traced. Shorter UV Speed routes subsequently complete
both maps with monsters enabled:

| Map | Recording author and download | Gameplay ticks | Health | Kills | Sampled views |
| --- | --- | --- | --- | --- | --- |
| MAP09 | [Vaclav Kunes](https://dsdarchive.com/files/demos/doom2/31215/lv09-101.zip) | 2,153 | 87 | 25/205 | 62 |
| MAP20 | [Ian Sabourin](https://dsdarchive.com/files/demos/doom2/32829/lv20-034.zip) | 1,220 | 44 | 6/71 | 35 |

Combined with the 30 UV Max completions above, these establish normal-start
individual-map completion for all 32 classic DOOM II maps: 170,423 gameplay ticks
and 4,883 sampled views. They do not prove complete exploration, every intended
route or continuous campaign play. Temporary comparison code and engine
diagnostics were removed; no additional permanent harness was added.

## Continuous campaign checks

Temporary playback code drives the existing session, campaign, intermission and
finale classes through whole recordings, retaining inventory and random streams
between maps. Views are sampled once per game second, with no prepared keys,
cleared monsters or repositioned players. This is accelerated headless execution,
not a native real-time input or audio check.

| Campaign | Recording | Completed maps | Recorded commands consumed | Sampled views | Final health |
| --- | --- | --- | --- | --- | --- |
| Episode 1 | [Vile](https://dsdarchive.com/files/demos/doom/38713/ep1-1818.zip) | 9 | 42,572 | 1,217 | 5 |
| Episode 2 | [Radek Pecka](https://dsdarchive.com/files/demos/doom/43738/ep2-2911.zip) | 9 | 65,493 | 1,872 | 144 |
| Episode 3 | [Versharp](https://dsdarchive.com/files/demos/doom/43827/ep3-0348.zip) | 8 main maps | 9,604 | 275 | 45 |
| Episode 4 | [Tatsurd-cacocaco](https://dsdarchive.com/files/demos/doom/43897/ep4-2058.zip) | 9 | 50,720 | 1,450 | 160 |
| DOOM II | [Vile](https://dsdarchive.com/files/demos/doom2/26850/30uv2657.zip) | 31, including MAP31 | 59,585 | 1,911 | 120 |

Episode one's initial adapter advanced intermission counters on the same tick
that it initialised them, loading E1M2 one command too early. Correcting the
temporary adapter's input phase fixes that failure; no production change was
needed. All nine level-start command positions then match the pinned C engine.
Episode three's longer UV Max movie stalls in E3M4; the completing speed route
above verifies its main campaign, with E3M9 covered separately.

The [continuous DOOM II recording by Radek Pecka](https://dsdarchive.com/files/demos/doom2/26849/30uv2609.zip)
found a real crash on completing MAP08. `parseInt` uses base-zero rules, so `08`
and `09` fail and the par table receives index −1. Par lookup and intermission
artwork selection now use Meh's decimal `int` conversion for canonical map names.
The extended existing count-up check reproduced the abort before the fix.
Afterwards its twelve assertions pass, as do six real-IWAD intermissions,
including MAP08 and MAP09. Root and independent game builds pass.

The corrected Radek Pecka run completes 23 maps before stalling in MAP23.
Comparing each gameplay tick against C matches position, movement, view, health,
armour, current/pending weapons, ammunition and gameplay randomness through
MAP22. At MAP23 tic 748, Meh consumes one extra
random draw. Actor dumps isolate one Lost Soul; temporary C logging confirms
that its nested charge-impact action replaces the outer move's shared collision
result. C then uses the nested move's successful `floatok` value after its own
move returned false. Meh keeps movement results separate and does not reproduce
that incidental side effect. No production change was made for this recording.

Vile's alternate recording completes all 30 main maps plus MAP31 and defeats
the Icon of Sin. It ends on the final statistics screen, so the temporary check
then supplies the normal advance inputs, waits for the departure and advances
the final story to its rendered cast. Both ending assertions pass. These UI
actions occur after recorded gameplay has completed; no gameplay state is
prepared or corrected. MAP32 has its separate normal-start completion above.
Temporary playback code and C diagnostics are removed from the repository.

The final focused pass of existing launch, settings, input, menu, automap,
save-menu and finale files passes 406 assertions with the classic DOOM II IWAD.
The optional automap C-reference case is skipped without its external fixture.
Root and independent game/viewer builds pass with `mehc` 0.74.0. IWADs and
recordings remain outside Git; no release number or tag was assigned.

## Engine and application observations

### Resources and rendering

Foundation builds and its native lifecycle, canvas and resize checks pass.
The checked WAD reader, classic map decoder, fixed-point arithmetic, binary
angles and independent random streams are implemented. All 36 Ultimate DOOM
and 32 DOOM II maps in the supplied classic IWADs decode successfully; 17,210
arithmetic, random and table samples match the pinned C reference.

Palette, patch, flat and wall-texture decoding, a reusable 320 × 200 indexed
framebuffer, and GPU-safe texture updates with per-draw sampling are implemented.
The world preview renders BSP walls, floors, ceilings, sky, lighting and masked
wall textures. Projection, BSP-side calculations, wall columns and packed floor
spans match 23,787 samples from the pinned C renderer routines.

The full-width status-bar view uses 168 world rows with its horizon at row 84;
the weapon shares the original 16-pixel upward offset. Walls, planes, sprites,
masked textures and fuzz clip above the HUD. View setup and weapon clipping
match 368 projection rows and 42 column cases from the pinned C routines, with
additional classic/widescreen, free-look and expanded-FoV scene checks.

World sprites paint from far to near, preserving incoming order for equal scales.
The sort matches 320 pinned C cases with up to 512 sprites. Pixel checks cover
spectres sampling farther sprites, equal-scale overdraw and clearing stale draw
entries. Sorting reuses its projection storage and leaves world depth unchanged
so earlier sprites cannot block later ones. Live sessions collect each visible
sector once in BSP order, then follow its head-inserted actor list. Relinks change
equal-scale overlap; cached sectors also supply sprite lighting after direct
coordinate changes. Checks cover both sides of a portal, shared-sector BSP leaves
and visible overlap across save/load.

Horizontal sprite edges use the original rounding and reciprocal texture steps;
mirrored rotations retain their patch anchor. These calculations match 8,192 C
samples at classic and wider viewport widths, including off-centre offsets and
scales immediately above and below 1:1.

Scaled world sprites retain and draw their checked WAD posts independently,
including adjacent and overlapping posts. The post sampler matches all 819,200
pixels and final fuzz phases in 4,096 C cases covering transparent gaps, clipping,
colour maps, view heights and free look. Synthetic mask-only patches still work;
post storage is owned, and sampling never reads beyond a checked lump.

Masked wall columns covered by one patch also draw its original posts, using the
wall reciprocal and saved clipping bounds. All 819,200 pixels and drawn-row depth
updates match 4,096 pinned C column cases. Horizontal patch origins and texture
wrapping select the source column; vertical patch origins remain ignored on this
raw-column path, as in the original. Overlapping patch columns retain a safe
composite fallback rather than reproducing the original medusa memory-read bug.

World sprites now clip against saved wall silhouettes, including height tests,
closed portals and the original side test for segments crossing a sprite's depth.
Masked wall columns paint between sprites and are consumed once per frame;
remaining columns paint after the sprites. This replaces per-pixel depth rejection
for sprites, preserving transparent fence overlap and spectre backgrounds.

The clipping path matches 1,024 cases from the pinned `R_DrawSprite`, including
6,553,600 raster pixels, clip bounds, consumed masked columns and final fuzz phase.
Scene checks cover a farther sprite and nearer spectre separated by a fence,
reversed actor input order, and resetting the cached data on subsequent frames.

### Campaign and recorded gameplay

Campaign checks render all 68 supplied classic maps at eight view angles.
Every map also runs a 350-tick movement/use/fire script on skills three and five,
with actor, weapon and HUD rendering plus encountered sound and map-music checks.

All 136 combinations reach a mid-run save and continue identically after reload,
including ordered audio events and saved world/exploration state. These runs
cover 47,600 scripted ticks plus their resumed continuations.

Checked single-player demo decoding supports original 1.9 and longtics command
streams. All seven built-in recordings in the supplied IWADs drive the headless
simulation for 16,415 ticks, including fire/use commands and ordered audio events,
and continue identically after midpoint reloads. Command decoding matches 4,096
pinned C cases; another 4,096 cases verify recorded movement and turning.

The complete pinned C engine also runs headlessly for deeper gameplay comparison.
All seven supplied recordings match 69 player/view/inventory/combat/random-state
and animation fields at every one of their 16,415 ticks: 1,132,635 direct field
samples. These include power-up timers, keys, owned weapons, ammunition capacities,
backpack state, weapon/flash states and timers, weapon position, body animation and
teleport reaction time. Inactive weapon/flash timers are normalised to zero.

This comparison exposed
and corrected fresh-game button latches, slide-trace rounding, dead-player command
handling and pickup height clipping during lift movement. Sliding uses the original
path traversal; corpse friction retains movement commands; height clipping checks
live thing contacts before geometry, preserving the dropped-weapon pickup on MAP26.

At every tick, the traces also compare actor counts and two ordered 32-bit
fingerprints over 21 actor fields: type, position, momentum, angle, floor/ceiling,
dimensions, flags, health, state/tics and monster decision counters. The separately
owned player and immutable teleport destinations are excluded from actor hashes.

The same recordings also match paired fingerprints for sectors, lines and sides
at every tick, including floor/ceiling heights and flats, light levels, sector and
line specials, tags, flags, wall textures and scrolling offsets. Texture names are
normalised to the original resource indices before comparison.

Paired fingerprints over each sector's live actor chain also match at every tick,
including ordering and cached membership during movement and projectile actions.
The collision block lists match paired fingerprints at every tick too, including
the player's membership, per-cell order and the linked objects' live state.

Actor relationships, rendering, cosmetic randomness and audio equivalence require
their separate checks; matching fingerprints do not prove complete world equivalence.
The title/credit/demo cycle is connected: normal launch starts on the title
without an open menu, then plays the supplied recordings with their original
music, sound effects and HUD. Sequence entries and page deadlines match 120
pinned C cases across shareware, registered, Ultimate and DOOM II variants.

Headless checks complete and repeat both supplied games' full cycles, including classic
and widescreen demo frames. Menus leave recordings running; focus loss suspends
them. Recordings have separate worlds, cannot be controlled or saved, and are
discarded when starting or loading a real game. These checks do not establish
exact DOS demo synchronisation.

Recorded HUD messages use the demo's session. Forced F8/F11 settings notices
remain visible when messages are disabled, expire after 140 demo ticks, and
reset with the next recording. Title/credit pages do not tick the level HUD.

Earlier title/demo attempts produced no usable display-link events in the
sandbox. Later checks with normal desktop access reached recorded gameplay;
the current results and the subsequent audio-shutdown fix appear under
"Current desktop checks" above.

Movement runs at 35 Hz with thrust, friction, wall sliding, steps and gravity.
Dead player bodies retain the original quarter height and can be flattened by
closing ceilings. Corpse clipping, step-edge friction and signed movement
substeps match 2,344 cases from the pinned C routines; body dimensions survive
save/load, including migration of older saves.

### Map mechanics and world movement

Manual doors, tagged door switches and crossing-triggered doors update the
world through stable sector thinker indices. Mouse turning and optional vertical
free look, a DOOM-style main menu and persistent settings are available.

Switches use the original 40 texture pairs and game tiers, searching pair order
before wall-part order. All 176 eligible names and 8,192 activation cases match
C, including unrecognised prefixes, first-button-slot press origins and repeated
presses that retain their original reset texture and countdown across saves.

Normal and secret exit switches and walkover exits advance using the
original campaign routes, including returns from secret levels.
Intermissions show the original map backgrounds, animated statistics, elapsed
time, par times and episode location screens, with their music and sound effects.

Single-player kill totals include monster infighting.
The original episode stories and artwork, episode-three bunny scroll, DOOM II
mid-campaign and secret-level stories, and interactive cast ending are implemented.

Finales use the original text, backgrounds, sprite states, music and sound effects.
Cast walk, attack and death timing, attack alternation, repeated input and sounds
match 32,768 C states. All seventeen names and type order match the original;
labels retain its centring for odd and even widths. Zero-duration cast frames
advance on the next tick instead of receiving the pause for indefinite frames.

Normal and fast lifts, cycling platforms, platform stop/restart triggers,
raised/lowered floors and stair builders are implemented. Grounded players ride
moving floors; obstructed lifts reverse. Door and floor thinkers share their
original activation order; tagged actions skip occupied sectors.

Platform movement and rider clipping match 2,000 samples from the pinned C routines.
Moving ceilings, fast/slow/silent crushers, crushing floors and crusher
stop/restart triggers are implemented. Crushing handles players, monsters,
corpses and dropped items; stopped and moving crushers survive save/load.

Ceiling position, clipping, reversal and slowdown match 4,800 pinned C samples.
Texture-height floor raises and donut platforms are implemented, including
MAP07's arachnotron exit-step trigger.

Sector flicker, strobes, glow and fire flicker, tagged lighting triggers, scrolling
walls, animated wall textures and liquids, and timed doors are implemented.
Lighting intensity, timing and random-state progression match 2,400 pinned C
samples; all effect timers and scrolling offsets survive save/load.

Normal and repeatable teleporters resolve tagged destinations, preserve destination
facing and apply the original 18-tick arrival pause, with animated teleport fog.
Teleport destination order, arrival state, fog positions and sounds match 8,192
C cases for players and monsters. Fog retains explicit world height zero even
when its forward offset crosses into a neighbouring sector with a lower floor.

Door use matches 8,192 C cases across manual/tagged locks, card/skull combinations,
active door states, open-only thinker replacement and timer preservation. Locked
doors show the original door/object messages and use the global failure-sound
origin. Manual reversals remain silent; tagged opening sounds are suppressed when
the ceiling is already at its destination, while new manual doors still sound.

Gun-triggered doors and floor switches respond to hitscan impacts. Monsters open
ordinary doors and use permitted crossing triggers and teleporters. Players can
telefrag occupied destinations; monsters can do so in the Icon of Sin arena.

Teleport occupancy uses the original padded block bounds and live column/head
order. With controlled death callbacks, 4,096 C cases check victim order, random
draws, re-linking, oversized targets, player radii and shootable zero-health bodies.

A six-second movement sequence
matches 1,050 position, momentum and angle samples from the pinned C routines.

### Player, weapons and HUD

Player step smoothing, landing recovery, live/dead camera bobbing and vertical
clipping match 3,840 pinned C steps. Hard falls emit the original landing grunt
at the vertical thinker phase; mid-air saves preserve its timing and recovery.

Weapon sway uses the camera's cached bob at the original ready-action phase,
retaining its fixed-point position through attacks, lowering and raising.
These pose actions match 8,192 pinned C cases across all nine weapons; saves
retain the pose and cached bob, with migration for earlier formats.

Level entry raises the selected weapon from below the screen, retains its
horizontal pose between campaign maps and plays the chainsaw startup sound.
Setup and its first sixteen ticks match 1,836 pinned C samples; saving during
the raise preserves its completion and first attack.

Weapon and flash presentation retain fractional bob coordinates and the original
half-texel vertical origin. The overlay uses checked posts, stays fixed during
free look and ignores world depth. Its complete pixels and fuzz phases match
1,024 C rasters across fractional positions, clipping, flips, power-up colour maps
and classic/wide canvas widths. Both games also check the live application's
fractional bobbing threshold without advancing simulation or randomness.

World sprites, solid decorations, original object animations, pickups, keys and
the original status bar are implemented. The face animates glances, weapon-pickup
grins, directional damage, sustained firing, invulnerability and death using the
original priorities and timers (checked against 600 pinned C ticks). Face animation
resets on level entry and loading; it uses the separate cosmetic random stream.

Objects use the pinned 967 states and
137 object definitions; checked sprite posts and saved wall silhouettes clip
them against geometry.
Non-missile vertical movement matches 3,600 pinned C samples for gravity,
floating and height clipping. Hanging decorations retain their height when a
ceiling rises, and hanging corpses fall from their death position.

Weapons use local lighting, fullbright flash frames and the original power-up
colormaps. Partial invisibility shares the spectre fuzz renderer (checked against
360 pinned C columns with and without the status bar); invulnerability leaves the
sky unchanged, while infrared uses the original almost-fullbright map. Power-up expiry uses the original blink
thresholds and precedence.

Damage, pickup, radiation and fading berserk palette effects follow the original
selection rules, checked against 6,552 pinned C combinations. Berserk retains its
punch strength after the tint fades; saves preserve the fade counter. Older saves
retain berserk strength with the tint already faded.

Weapon fallback preferences and melee damage, spread, turning and random draws
match 8,192 pinned C cases. Ammo recovered from zero selects the original preferred
weapon. Berserk enables fist/chainsaw toggling, punches face their target, and
chainsaw contact produces the original next-tick lunge, preserved in saves.

Blood and puff effects match 4,096 pinned C samples for jitter, animation, timing
and random draws. Impacts precede pain/death processing, punches omit wall sparks,
and sky walls suppress puffs. Zero-damage traces leave targets unprovoked.

### Collision, combat and inventory

Hitscan uses ordered line and actor-diagonal intersections, clips autoaim through
openings and backs impact points away from their surfaces. A 10,240-scene C
comparison covers traversal, three-angle bullet aiming, BFG spray damage/random
progression and the ordered secondary-explosion positions, including height zero
above a lowered floor. Another 10,240 scenes use the original BLOCKMAP walker
and iterators; both retain their original 8,192 scenes.

Loaded maps use the original cell stepping and per-cell actor order, including
movement re-linking and exact intersection ties. A further 4,096 C cases check
cell visits and block-list changes. Saves preserve spatial order; older saves
reconstruct it in saved thinker order.

Visibility uses BSP traversal, portal clipping and directed REJECT bits, checked
against 24,576 C cases across rooms and successive openings. Monsters can see
exposed parts of a target; blast visibility runs from victim to explosion. The
original horizontal sight-side quirk is retained.

Blast order and falloff match 8,192 C cases, including removal and re-linking during
damage callbacks. Delayed barrel chains retain their sound and simulation order
through save/load.

Health, armour, ammunition, weapons, backpacks and power-ups enter inventory;
keys unlock matching doors. Health and ammunition carry between maps.
Campaign progression and death restarts retain random-stream progression;
new games clear it. Level changes clear keys, temporary powers (including
berserk), pending weapon switches and level counters while keeping permanent
equipment. A player killed on the exit tick enters the next map reborn.

Weapons fire with the original animation states, ammunition costs and damage
quantities. Former humans, shotgun guards, imps and demons detect, chase and
attack; projectile enemies, lost souls and several DOOM II attacks are also wired.

Combat includes hitscans, missiles, explosions, armour, pain, death, drops,
infighting, damaging floors and several boss exits. Death supports restarting
the current map. Combat timing is deterministic in headless input checks.

Ultimate DOOM and DOOM II boss-death conditions, action tags, door speeds and
exits match 4,096 C cases. Each Keen loses solidity independently; the last Keen
opens tag 666 even after the player dies. A live door test and MAP07 floor/save
continuation checks cover the resulting world actions.

Impact and explosion knockback use their physical origin while retaining attacker
credit. Damage, armour, invulnerability, god mode and thrust match 2,464 pinned C cases.
Monster retaliation delays, same-species hitscan infighting, arch-vile retaliation
rules and lost-soul damage reactions are implemented. Death retains momentum,
lowers the viewpoint, turns towards the killer and closes automap; damage links
and retaliation counters survive save/load with migration of older saves.

Player walking, attack, pain and death body states use the original timers.
Pain sounds and normal/severe/gibbing death cries occur on their original frames;
death immediately interrupts weapon attacks and lowers the gun. Body states,
pending sound timing and raw death health survive save/load without replaying
actions. These rules match 13,608 ticks of the pinned C thinkers and actions.

Projectile launch angles, integer vertical aim, spawn half-steps, initial impacts,
timing and random draws match 960 pinned C samples. Player missiles autoaim to
either side of the crosshair; revenants use the raised muzzle and mancubi use the
original spreads. Solid scenery stops projectiles, barons and hell knights share
projectile immunity, and missiles cross monster-blocking lines. Map and effect
spawning consume the original lastlook random draws in object order.

Twelve combined melee/projectile actions match 8,192 additional C cases, covering
dead and null targets, fast missile speeds, shadow aiming, launch clocks, spreads,
sound origins and revenant tracking references. Cacodemon melee remains silent;
baron attacks retain the original facing behaviour. Ordinary missiles retain
their source without carrying an unused homing target.

Actor motion completes horizontal movement before the vertical step, using the
original signed substeps, friction, missile impacts and sky-wall removal.
Lost-soul floor bounces follow the Ultimate DOOM and DOOM II rules. These paths
match 6,318 pinned C physics steps. Missiles check things in live block-list order;
cached actor ceilings survive save/load and are reconstructed for older saves.

Explosion damage carries its original source explicitly: rockets retain their
launcher, arch-vile blasts use the caster, and barrels use their remembered target
rather than the last damaging actor. Barrel damage, death and blast attribution
match 8,192 pinned C cases, including lethal hits and active retaliation thresholds.

Monster damage and death match 16,384 C cases across twenty monster/barrel types,
covering pain and retaliation, charging skulls, knockback, fatal and gib states,
dropped items, immediate sounds and random progression. Kill credit uses each
actor's live flag, including after saving and loading.

Ordinary movement also checks live block-list contacts before lines. Pickups occur
within each position attempt, including blocked moves and movement substeps,
using the player's current height before vertical motion. Moving sectors can
touch pickups during player clipping; stationary bodies do not run extra queries.

These contact and health-bonus paths match 4,096 pinned C cases. Bonus flashes
accumulate across pickups and survive saving above one hundred ticks; duplicate
single-player keys disappear without posting another pickup message.

All 36 item types use their current sprite for identification and the original
grant quantities, dropped-item exceptions, power refresh rules and HUD messages.
These grants, capacities, weapon selections, sounds and messages match 11,520 C
cases across all five skills in Ultimate DOOM and DOOM II.

Monster missile decisions, forced retaliation, ambush wake-up and player-search
cursors match 8,192 pinned C cases. Monsters reacquire the player after infighting;
cyberdemon and spider mastermind wake-up sounds play at full volume. Saves retain
each monster's search cursor, with migration of older saves.

Chaingunner and spider-family refire checks retain separate random-byte thresholds
of 40 and 10. Boss death screams use full-volume global origins. Refire decisions,
pain/death sounds, random variants, player death cries and hitscan actions match
4,096 C cases across all 137 actor types. These include null/dead/hidden targets,
shadow facing and the original random draws between shotgun wall impacts.

Monster hitscan actions finish shots at an existing dead target, retain the
burst's base angle and use the original sound/aim ordering.
Flying monsters adjust height in four-unit steps when approaching a passage.

Monster door use follows touched-line order, respects secret and locked doors,
and reopens closing doors without closing waiting ones. Walking responses and
chase selection match 4,096 scripted C cases; map fixtures check contact order,
height adjustment and save/load continuation.

Gunshots leave persistent sector sound targets, including in empty sectors.
Newly spawned and resurrected monsters can hear earlier shots; moving into an
unheard sector does not carry old hearing along. Flood reach and sound-blocking
depth match 8,192 pinned C cases. Saves retain sector targets and stable source
identifiers; older saves infer hearing from actors in occupied sectors.

### Triggers and thinker scheduling

Player use traces share the original fixed-point BLOCKMAP traversal with shooting.
Diagonal intersections, equal-distance line order, side checks and blocked-use
feedback match 8,192 pinned C cases; only the first encountered special is used.

Crossing triggers run during each successful movement substep in reverse contact
order. Remaining contacts see live positions and line specials after callbacks.
Nested checks can replace the shared queue; teleport occupancy checks clear it.

8,192 pinned P_TryMove cases verify that traversal. Teleports take effect before
remaining movement, and original projectile-specific trigger exceptions apply.
Sector crushing visits the original padded block bounds in column-first order,
following live actor links after damage, removals and re-linking. Its traversal
matches 8,192 pinned C cases; crushing random order and save continuation are checked.

Doors use the same plane movement and sector clipping as crushers and lifts.
Normal, fast and timed doors match 10,400 pinned C ticks for heights, obstruction
reversals, waits, thinker removal and sounds; closing doors flatten corpses and
remove crushed drops without damaging living obstructions.

Actors, the player body and sector effects share one ordered thinker schedule.
Runtime additions receive their same-tick turn and removals are deferred as in
the original; 120 callback/removal permutations match the pinned C scheduler.

Player thinking, power timers and floor hazards precede that schedule. New saves
retain the complete interleaving; older saves retain their recorded group order.

### Monster behaviour

Arch-vile fire attacks and corpse resurrection, and the Icon of Sin's spawn cubes,
monster creation, telefragging and death sequence are implemented. Their stable
entity links and timers survive save/load. Invisible boss destinations stay hidden.

Arch-vile corpse selection, raw position checks, resurrection states and shadow
facing match 4,096 C searches, including crushed ghost monsters and low ceilings.
Six fire actions match another 4,096 C cases with controlled sight and empty
blast surroundings, except for correcting the original initial X-for-Y typo.
Blocked initial tracking now leaves fire at the victim's actual position. Corpse
tracking, target-mass launch, missing fire links, sounds and random draws retain
the original rules.

Monster melee uses original species radii and matches 4,096 C decisions even
when body dimensions change; resurrected ghosts retain exact save continuation.
Nightmare uses faster demon states and fireballs, immediate initial monster
reactions and delayed random corpse respawns at their original map positions.

Occupied respawn points retry later. Spawn points and respawn counters survive
save/load, including migration of existing MehDOOM saves.
Nightmare respawn occupancy, fogs, restored dimensions, ambush flags and random
order match 1,024 C cases. Pain-elemental spawns and death bursts match 2,048 C
cases, including failed-spawn damage, the original soul cap, target-facing charges
and shadow aiming. New actors retain the original zero movement direction;
death-burst souls preserve movement, state clocks and sound timing across saves.

Revenant missiles keep tracking living targets through occlusion and leave rising
puff and smoke trails, with bounded turning and deterministic save continuation.

### Transitions, intermissions and finales

Original paired-column screen melts join new games, restarts, loads, intermissions,
stories and finale art. Their pixels, timing and random progression match 480 C
samples. Simulation pauses during transitions; menus remain usable over them.

Melts and intermission animations share the cosmetic stream with status faces
and sounds. Entering-screen animation resets follow the advance sound; all
episode delays, frames and resets match 8,192 C background states.

Count pauses, percentages, time/par values, ordered sounds and skip handling
match 32,768 C states. Leaving the location screen retains the original ten-tick
departure pause, whether the four-second wait finishes naturally or is skipped.

Map-pointer visibility follows the location countdown, stays solid during
departure and persists between intermissions. Marker bounds and alternate-arrow
selection match 8,192 C cases, retaining patch offsets and the original strict
screen-edge tests instead of clipping artwork.

### Acceptance limits and campaign exits

At that earlier stage, complete campaign playthroughs and broader map-special/menu
acceptance had not been established. The profiles below record four ten-second
and two two-minute native runs. Current map routes, continuous campaign results,
wide-view, audio and desktop checks appear at the top of this page.

Level completion clears keys, temporary powers, palette effects and weapon
lighting before intermission/finale presentation. Health, armour, ammunition,
weapons and completed-level statistics remain intact. Cleanup matches 512 pinned
C `G_PlayerFinishLevel` cases; next-map setup resets the per-level counters and
pending weapon change separately.

IWAD line-exit checks activate all 24 switches and 35 walk-over exit lines in
Ultimate Doom, and all 20 switches and 59 walk-over exit lines in DOOM II.
Four Ultimate Doom and five DOOM II exit lines select secret destinations.

Checks use front-side use rays or actual player movement during simulation
ticks, retain the original walk-over line specials and decode each destination.
Fixtures place a standing player near each exit, clear obstructing guards through
damage/death updates and prepare closed exit doors/floors through activation and
mover updates. MAP32 includes killing its four Keens to open the exit door.

Line exits cover 33 Ultimate Doom maps and 31 DOOM II maps. Separate fixtures
cover the other four endings through actor damage and death callbacks: E1M8
lowers its tag-666 barrier, crosses the teleporter and completes on its finale
floor with low-health survival and god-mode removal; E2M8/E3M8 finish through
their boss deaths, and MAP30 through brain death. Every map in both campaigns
therefore has a checked exit mechanism. These fixtures do not prove navigation
from map starts, reaching every prerequisite in normal play or complete
playthroughs.

Intermissions and finales continue behind the main menu, Options, Help and
confirmation screens, following the original game-state dispatch. Checks at
30, 60 and 144 display frames per second retain count/sound order and global
time while the old map stays frozen. Both IWADs' departure checks preserve the
menu and released pointer across automatic map/story transitions; a new map
waits for menu dismissal before running.

While a live level is paused or covered by a menu, its status-bar face and HUD
message timers continue at 35 Hz. Each HUD tick consumes the original cosmetic
random draw; gameplay randomness, actors, powers and weapon animation remain
frozen. Timing checks cover these paths at 30, 60 and 144 display frames per
second, including message expiry and focus suspension.

Finale tick and cast input behaviour match 16,384 pinned C states, including the
DOOM II button guard, held inputs, direct world-done routing, automatic episode
art and cast restart/wipe requests. Platform input checks cover use, fire and
held weapon commands without relying on keyboard repeat.

Episode one's ending uses HELP2 for shareware/registered DOOM and CREDIT for
Ultimate Doom, matching their default executable versions.
Finale text matches 512 images from the pinned C renderer with a synthetic font
and tiled background, including reveal timing, variable glyph widths, blank
character spacing, newlines and stopping the entire text at the right edge.

Bunny scrolling, end-stage placement and presentation-triggered pistol sounds match
512 pinned C images and sound sequences using synthetic patches, including skipped/repeated draws and
the sound-stage state retained across finales. Tick catch-up does not emit sounds
for undrawn stages; starting a presented sound uses the shared cosmetic stream.

Icon of Sin cube launch, arrival, player search, distribution and explosions pass
the applicable cases in the existing 4,096-case C comparison. Unusable launch
countdowns now use a finite distance-based fallback; expired zero/negative
countdowns arrive instead of producing immortal cubes. These intentional fixes
are excluded from the historical comparison and covered by focused checks.

Older saves with negative cube countdowns still load, then complete the arrival
with deterministic continuation. Negative timers remain invalid for ordinary
monsters. Existing MAP30 simulation and spawn-cube continuation checks pass.
See [NOTICE.md](../NOTICE.md) for pinned source revisions and attribution.

### Audio

Doors, switches, platforms, teleporters and menus now emit WAD sound effects,
with checked DMX decoding, resampling in Meh, distance attenuation and stereo pan.
Gameplay sound uses the original eight channels, with all 108 priorities and
origin replacement rules. Selection, interruption and retirement match 8,192 C
operations. Player sounds retain a separate origin from global/UI effects;
actor removal sends ordered stop commands. Native tests cover voice exhaustion,
priority replacement, completion, rapid reuse and independent music playback.

Spatial parameters match 8,192 further C samples, retaining the 200-unit close
range, integer volume rounding, original stereo separation and the map-eight
distance exception. Native checks verify these values reach the playback voices.

Playing effects follow moving actors and listener movement/turning without
restarting their buffers. Update traces match 4,096 native channel states against
the original C routine, including fixed sector origins, volume changes, natural
completion and actor removal. Local/player and global effects retain their
original parameters until completion or replacement.

Sound-start eligibility and pitch random draws match 16,384 C starts across all
108 effects. Audible starts advance the cosmetic stream immediately, including
when pitch shifting is disabled as in the default Doom configuration. Pickups,
chainsaws, muted/distant sounds and map-eight exceptions retain their original
rules. The chaingun alias uses its linked pistol sample.

Audio stops on focus loss and shutdown. Audio-device failures are reported while
allowing the game to continue.
Title and level music now plays through the macOS General MIDI synthesiser,
loops independently of game/display ticks and pauses on focus loss. Checked
MUS conversion matches the pinned C converter byte-for-byte across the supplied
DOOM and DOOM II music tracks, including the Ultimate DOOM episode-four choices.

The rerelease's wider status-bar artwork is centred behind the classic HUD widgets.

## Earlier usage and save-format notes

Requires Apple Silicon, macOS 26, a Metal 4 GPU and SDK, and Meh v0.74.0.

```sh
mehc build
./doom --iwad "/path/to/DOOM.WAD" --check
```

`--check` validates the selected map and its textures headlessly. Without it,
the application opens the title and main menu in a resizable 960 × 720 window,
using nearest sampling and corrected 4:3 proportions. Close it or use Command-Q
to quit. Wider rerelease title artwork is scaled to fit and centred with margins.

Select New Game, choose an episode (DOOM) and a skill level to start a campaign.
Nightmare asks for confirmation. Cancelling these choices keeps the current game.
An explicit `--warp` launches the requested map directly, using `--skill` when supplied.

Both tools use Meh’s `args` and accept `--iwad` or `-i`. MehDOOM also accepts
`--skill`/`-s` and `--warp`/`-w`. Run either executable with `--help` for its
generated option list.

Add `--nomonsters` to explore without map-spawned monsters, including lost souls.
Items, keys, barrels and decorations remain. The launch preference applies to new
games, level changes and restarts; loading a save retains the actors it contains.

`--fast` speeds up monster attacks and the original three fireballs without
changing the skill level. `--respawn` enables the original corpse respawn rules
on any skill. These launch flags remain in force across restarts, level changes
and save loads; they are independent of Nightmare’s other rules.

Use WASD to walk
and strafe, the mouse to look around, Left/Right to turn, Shift to run, and E to
use doors and door switches. Up/Down also walk forwards/backwards. Vertical
free look shifts the horizon within the classic renderer; it can be disabled.

Escape pauses the world, opens the main menu and releases the pointer. Choose
Resume Game or press Escape again to resume. After a focus change or fullscreen
transition, click the game view to capture the pointer again.

P (or F15/Pause) explicitly pauses gameplay and music, preserving pause while
menus are open. F1 shows the IWAD's original help screens; F4 opens sound controls.
F6 chooses a quicksave slot on first use and asks before later overwrites; F9
asks before loading that slot. F7 confirms ending the current game, and F10
opens quit confirmation. Use Fn with function keys when macOS reserves them.

F8 toggles HUD messages and F11 cycles the five original gamma levels; both are
also available in Options and saved with local preferences. Game presentation
uses the original gamma tables and palette quantisation; inspector previews keep
the unmodified WAD colours. Settings feedback remains visible with messages off.

Controls use held key state and fixed
35 Hz ticks, independently of macOS key repeat and display refresh. Focus loss
pauses the world and clears held controls. Walk over items to collect them;
locked doors report the required key. New Game restarts the map selected at launch.

Use E on an exit switch to finish the map. During intermission, press Enter,
E, Space or left-click to finish the statistics count-up; press again to proceed
to the next-map screen. It advances automatically, or another press skips the wait.

DOOM II stories continue when fire, use (E) or a weapon key is held after the
first 51 ticks. DOOM I episode stories advance automatically to their ending art;
the art remains until a menu action. In the DOOM II cast ending, key presses play
the current monster's death animation; repeated input during a death does not
restart it. As in the original ticker, held command buttons restart the cast.

Escape opens the menu during intermissions and finales.
Their animations and automatic departures continue while the menu is open;
gameplay remains paused under a menu after the next map loads.

The status-bar face and message timers continue during gameplay pause and menus.
During gameplay, Enter or keypad Enter recalls the last displayed HUD message
for four seconds, including with automatic messages off, while paused or over
the automap. Recall is silent; a new visible message replaces it. Starting or
loading a level resets the history. Enter still restarts after death.

Menu navigation, selection, sliders, closing and function-key actions use their
corresponding original sound cues. Save-name editing is silent, including
backspace and cancellation; F11 gamma changes remain silent as in the original.

Backspace returns through submenus (or to the previous Help page) without closing
the main menu. Letters select matching items, cycling when several share a
letter; Options scrolls to keep the selection visible. Number keys 1–6 select
save/load slots. During save-name editing these keys retain their text-entry
behaviour.

Tab toggles automap while the world continues running. Explored walls appear as
you see them; the computer area map reveals unexplored walls. Use +/− or the
mouse wheel to zoom, F to toggle following, arrows to pan with following off,
G for grid, 0 for the complete map, M to mark and C to clear marks. WASD still moves
the player; Escape pauses and opens the menu.

Follow, grid, mark and clear controls show the original four-second HUD messages,
including the mark number before placement. They respect the messages setting.
The automap also shows the original full level title, positioned using the HUD
font height. All 68 DOOM/Ultimate DOOM and DOOM II titles match the pinned source.

During gameplay, type `iddqd` for god mode, `idfa` for armour and ammunition,
or `idkfa` to include keys. Noclip uses `idspispopd` in DOOM and `idclip` in
DOOM II; it skips pickups and crossing triggers as in the original.

`idbehold` shows the power-up choices; append V, S, I, R, A or L for
invulnerability, berserk, invisibility, radiation protection, the area map or
light amplification. `idchoppers` grants the chainsaw and `idmypos` reports
fixed-point position and angle. Player and music cheats are disabled on Nightmare.

God and noclip flags persist through normal level changes and save/load;
a fresh game clears them. `idmus` followed by two digits selects music (episode
and map for Ultimate DOOM, track 01–35 for DOOM II). `idclev` followed by an
episode/map or a two-digit DOOM II map number starts that level with fresh gear
at the current skill. Warp and `iddt` also work on Nightmare. With the automap
open, `iddt` cycles through all walls, walls plus things, and normal discovery.

Its reveal mode persists across level changes and loads within the running
process; it is not archived. Selected music resets when a level loads.
Unavailable map or music data reports a visible error and keeps the current game.

Hold left-click to fire. Number keys select owned weapons: 1 fist/chainsaw,
2 pistol, 3 shotgun/super shotgun, 4 chaingun, 5 rockets, 6 plasma and 7 BFG;
8/9 also select chainsaw/super shotgun directly. Enter or E restarts after death.

Options provides free look, invert mouse, sensitivity, always run, fullscreen,
FPS display, sound volume and music volume (0 mutes). Widescreen expands the
horizontal field of view to fill a wide window or fullscreen display while keeping
the vertical view, weapon, HUD and menus proportioned. Classic 4:3 is the default.

Field of View adjusts the world view from 90 to 160 degrees in five-degree steps;
these angles are measured at 4:3, with widescreen adding horizontal coverage.
The default 90 degrees preserves the classic projection. HUD, menus and weapon
artwork retain their size as the world view widens.

Status Bar can be disabled to extend the 3D view to all 200 rows. Press `+` (or
`=`) to expand the view and `-` to restore the bar; keypad equivalents also work.
The preference is saved and applies to attract recordings too. Automap keeps the
status bar visible and uses these keys for zoom as usual.

With always run enabled, Shift walks.
Use Up/Down to select,
Left/Right or Enter to change a setting, and Escape to return; mouse selection
also works. FPS counts presented frames, so it falls while the view is idle.

Settings are saved atomically beneath
`~/Library/Application Support/MehDOOM/<IWAD identity>/settings.cfg`.
Save Game and Load Game provide six slots; F2/F3 open them directly. Save during
a live map; loading is also available from the title screen. Select a slot and
press Enter or click. For saves, type a description of up to 23 characters and
press Enter to save; Escape cancels editing. Existing descriptions can be edited,
and quicksave retains the selected slot's name. Saving an occupied slot replaces
it. Older unnamed saves keep their map/time labels.

F2 outside a game and F9 before choosing a quicksave slot show the original
centred refusal messages. A fresh key or left/right click dismisses the message
without also activating a shortcut or firing. Recorded demos continue behind
these notices; a real game's simulation waits for dismissal.

During intermissions and finales, F2 opens the main menu and selecting Save
leaves it there, matching the original refusal outside a level. No storage error
is shown, and the intermission or finale continues behind the menu.

Dead players can save and quicksave while still in a level, matching the original
menu rules. Loading retains the death state; Enter or E performs the usual restart.
F6 at the title plays the original refusal cue without opening a menu. During
intermissions and finales it leaves the current screen and quicksave slot intact.

Quicksave and quickload confirmations name the stored game using the original
multiline text. Each line is centred using the HUD font, with proportioned
placement in widescreen. Mouse clicks on the displayed Y and N select the
corresponding answer. Message layout and glyph drawing match 512 pinned C cases,
including blank lines, unusual characters and the original long-line buffer rules.

Nightmare and End Game confirmations use the same original text layout and
clickable Y/N glyphs. Their text and both quick-action prompts match the compiled
constants in the pinned header, including the unparenthesised `PRESS Y OR N.` footer.

Quick-action confirmation cues run before saving or loading, as in the original
deferred callbacks. Saves capture both random streams after those cues, and
quickload does not advance the freshly restored cosmetic stream.

Opening menus, pausing and saving leave existing effects playing; Pause affects
music only, matching the original sound controls. Offline native checks retain
the same voice and playback ticket through ten menu/pause paths. Loading and
other world changes, focus loss and suspension still reset stale effects.

Confirming Quit plays the original game-specific farewell sound, selected by
the global tick counter, then waits 1.5 seconds before closing. Gameplay and menu
input stop during the wait; the pointer is released immediately. The response
matches 512 pinned C cases, and all eight samples decode from each supplied IWAD.

Quit dialogs select the original eight messages for each game at opening time,
including their line breaks and DOS footer. All 256 tested selections match C;
all messages render with both supplied games' HUD fonts at classic and widescreen
widths. Click the footer's Y to confirm, or click elsewhere/right-click to cancel.

Saves live in the `saves/` folder beside the IWAD's settings and use a versioned MehDOOM format,
separate from Chocolate Doom saves. They include inventory, monsters and stable
entity relationships, both random streams, moving sectors, switches, explored
walls and automap marks. Writes replace a slot atomically; damaged, unsupported
or mismatched saves report an error and keep the current game intact.

Format 18 records each sector's active mover reference separately from its running
thinkers, preserving overlapping manual doors and later floor activations through
save/load. Earlier layouts retain their original single-mover constraint.

Format 19 also retains the global tick counter used for revenant homing. This
clock continues through menus, pauses, intermissions and finales, independently
of map time, and carries across level changes. Earlier saves recover their
previous map-time homing phase. Tracer steering, smoke, puff effects and random
progression match 4,096 cases from the pinned C routines.

Format 20 retains the next automap mark slot. Marks cycle through numbers 0–9,
replacing one mark at a time; clearing marks restarts at zero. Placement and
clearing match 512 operations from the pinned C routines. Earlier saves infer
the next unused slot, or restart at zero when all ten slots are occupied.

Format 21 retains each sector's live actor order and cached membership for sprite
collection and lighting. Duplicate, missing, removed and invalid links are
rejected before replacing the current world. Earlier formats rebuild these lists
from saved thinker order at the restored coordinates.

Marks use the IWAD's original `AMMNUM0`–`AMMNUM9` patches. Placement, patch
offsets and the original 5×6 edge bounds match 1,024 C drawing scenes at classic
and widescreen widths, also checked with both supplied games' digit artwork.

Options include `--skill 1..5`, `--warp EPISODE MAP`
for DOOM and `--warp MAP` for DOOM II. Unsupported options fail explicitly.
No game data is distributed. Keep Steam IWADs outside this repository.

## Recorded check commands and native profiles

<details>
<summary>Historical checks, commands and measurements</summary>

```sh
mehc test application_test.meh
mehc test canvas_test.meh
mehc test resize_test.meh
mehc test framebuffer_test.meh
mehc test keyboard_test.meh
mehc test pointer_test.meh
mehc test audio_test.meh
mehc test menu_audio_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test inspector_gui_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test title_test.meh
```

These checks create temporary non-activating native windows. Copied framework
tests retain their original layout and native fixtures.

The opt-in native performance check opens a focused 960 × 720 window without
mouse capture and plays effects and music at 10% volume. After warming up, it
measures scripted gameplay at 320 × 200 with god mode to retain normal lighting,
including palette conversion and Metal presentation. It defaults to ten seconds;
`MEHDOOM_NATIVE_SECONDS` accepts an integer from 10 to 300 for longer profiles.

It reports simulation rate, presentation rate, effect starts and maximum event
processing time, and requires simulation
to keep pace with 35 Hz. This checks the selected map and scripted route;
it does not establish complete campaign or widescreen performance.

The same test file includes an opt-in native quit check. It opens the quit
dialog, confirms it, sends the farewell through live audio, waits through normal
display-link events and requests native shutdown. Ultimate DOOM completed in
1.515 seconds and DOOM II in 1.512 seconds, each with one farewell start, 208
frame events, no gameplay ticks and no retained pointer capture on the current Mac.

```sh
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" mehc test native_runtime_test.meh
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" MEHDOOM_NATIVE_MAP=MAP29 mehc test native_runtime_test.meh
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" MEHDOOM_NATIVE_MAP=MAP29 MEHDOOM_NATIVE_SECONDS=120 mehc test native_runtime_test.meh
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" mehc test native_runtime_test.meh --run testNativeQuit
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" mehc test native_runtime_test.meh --run testNativeAttract
```

Initial ten-second results on the current Mac with `mehc` 0.74.0 (25 October
2026), using the invulnerability power-up:

| Map | Seconds | Ticks | Tick rate | Presentations | Effect starts | Maximum event work |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| DOOM II MAP01 | 10.009 | 351 | 35.07 Hz | 351 | 33 | 31.81 ms |
| DOOM II MAP29 | 10.027 | 350 | 34.91 Hz | 346 | 213 | 63.87 ms |
| Ultimate Doom E1M1 | 10.010 | 350 | 34.97 Hz | 350 | 20 | 33.47 ms |
| Ultimate Doom E4M2 | 10.000 | 350 | 35.00 Hz | 350 | 83 | 50.08 ms |

Extended profiles with god mode and normal level lighting:

| Map | Seconds | Ticks | Tick rate | Presentations | Effect starts | Maximum event work |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| DOOM II MAP29 | 120.003 | 4,200 | 35.00 Hz | 4,196 | 1,972 | 63.60 ms |
| Ultimate Doom E4M2 | 120.002 | 4,199 | 34.99 Hz | 4,199 | 879 | 53.92 ms |

All six profiles pass the same simulation timing tolerance and exercise actual
Metal presentation, palette conversion, effects and music. Some events take
longer than one simulation tick; bounded catch-up retains the measured pace.

These scripted routes do not establish complete campaign, longer continuous-play
or all-map performance.
Run the check in an active macOS desktop session with an awake display;
it fails explicitly if display-link callbacks are unavailable. Without
`MEHDOOM_NATIVE_IWAD`, it skips without opening a window or starting audio.

Headless engine checks:

```sh
mehc test primitives_test.meh
mehc test options_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test demo_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test attract_test.meh
mehc test wad_test.meh
mehc test resources_test.meh
mehc test renderer_test.meh
mehc test mechanics_test.meh
mehc test floors_test.meh
mehc test ceilings_test.meh
mehc test lights_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test animations_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test donut_test.meh
mehc test teleport_test.meh
mehc test shoot_specials_test.meh
mehc test nightmare_test.meh
mehc test tracer_test.meh
mehc test transitions_test.meh
mehc test shortcuts_test.meh
mehc test gamma_test.meh
mehc test damage_mechanics_test.meh
mehc test cheat_input_test.meh
mehc test missile_mechanics_test.meh
mehc test thinker_test.meh
mehc test level_state_test.meh
mehc test campaign_test.meh
mehc test automap_test.meh
mehc test intermission_test.meh
mehc test finale_test.meh
mehc test input_test.meh
mehc test menu_test.meh
mehc test menu_sound_test.meh
mehc test menu_timing_test.meh
mehc test settings_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test widescreen_test.meh
mehc test save_test.meh
mehc test mover_save_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test save_menu_test.meh
mehc test sound_test.meh
mehc test music_test.meh
mehc test hud_test.meh
mehc test inspector_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test inspector_test.meh
mehc test actors_test.meh
mehc test combat_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test advanced_monsters_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test combat_wad_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test sound_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test actors_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test mechanics_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test floors_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test teleport_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test campaign_runtime_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test campaign_exits_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test campaign_exits_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test menu_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test menu_timing_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test menu_timing_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test wad_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test wad_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test resources_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test resources_test.meh
bash tools/check-reference.sh
bash tools/check-level-completion-reference.sh
bash tools/check-render-reference.sh
bash tools/check-view-height-reference.sh
bash tools/check-sprite-order-reference.sh
bash tools/check-sprite-projection-reference.sh
bash tools/check-sprite-post-reference.sh
bash tools/check-sprite-post-reference.sh masked
bash tools/check-sprite-clipping-reference.sh
mehc test sector_links_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test view_height_test.meh
bash tools/check-movement-reference.sh
bash tools/check-demo-reference.sh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" bash tools/check-gameplay-reference.sh
bash tools/check-title-cycle-reference.sh
bash tools/check-player-body-reference.sh
bash tools/check-player-state-reference.sh
bash tools/check-platform-reference.sh
bash tools/check-ceiling-reference.sh
bash tools/check-door-reference.sh
bash tools/check-door-use-reference.sh
bash tools/check-switch-reference.sh
bash tools/check-light-reference.sh
bash tools/check-melt-reference.sh
bash tools/check-intermission-animation-reference.sh
bash tools/check-intermission-count-reference.sh
bash tools/check-intermission-marker-reference.sh
bash tools/check-cast-reference.sh
bash tools/check-finale-text-reference.sh
bash tools/check-finale-ticker-reference.sh
bash tools/check-bunny-reference.sh
bash tools/check-damage-reference.sh
bash tools/check-monster-damage-reference.sh
bash tools/check-cheat-reference.sh
bash tools/check-automap-reference.sh
bash tools/check-automap-marks-reference.sh
bash tools/check-map-titles-reference.sh
bash tools/check-quit-reference.sh
bash tools/check-message-layout-reference.sh
bash tools/check-sector-effects-reference.sh
bash tools/check-missile-reference.sh
bash tools/check-actor-motion-reference.sh
bash tools/check-position-contacts-reference.sh
bash tools/check-pickup-reference.sh
bash tools/check-player-height-reference.sh
bash tools/check-weapon-pose-reference.sh
bash tools/check-weapon-raster-reference.sh
bash tools/check-monster-reference.sh
bash tools/check-monster-actions-reference.sh
bash tools/check-projectile-actions-reference.sh
bash tools/check-tracer-reference.sh
bash tools/check-brain-reference.sh
bash tools/check-boss-death-reference.sh
bash tools/check-telefrag-reference.sh
bash tools/check-teleport-reference.sh
bash tools/check-vile-reference.sh
bash tools/check-vile-fire-reference.sh
bash tools/check-monster-spawn-reference.sh
bash tools/check-sound-channels-reference.sh
bash tools/check-sound-start-reference.sh
bash tools/check-sound-position-reference.sh
bash tools/check-sound-updates-reference.sh
bash tools/check-navigation-reference.sh
bash tools/check-noise-reference.sh
bash tools/check-use-reference.sh
bash tools/check-crossing-reference.sh
bash tools/check-sector-reference.sh
bash tools/check-thinker-reference.sh
bash tools/check-sight-reference.sh
bash tools/check-radius-reference.sh
bash tools/check-explosion-source-reference.sh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" bash tools/check-music-reference.sh
MEHDOOM_RENDER_ALL=1 MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test renderer_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc bench renderer_bench.meh
MEHDOOM_BENCH_WIDTH=568 MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc bench renderer_bench.meh
```

The reference check requires the pinned Chocolate Doom source at
`reference/chocolate-doom/`. It compiles an independent test oracle in `/tmp`
and cleans it up afterwards. The game does not link the C engine.

The full gameplay check additionally needs CMake and SDL2 development files.
It builds a temporary reference copy with mixer/network libraries disabled and
runs SDL's dummy drivers with rendering and sound off. Use
`MEHDOOM_GAMEPLAY_REFERENCE_DEMO=DEMO1` to check a single recording.

Literal lookup tables are reproducible with `bash tools/import-tables.sh`; original
object and state tables with `bash tools/import-actors.sh`, and story text with
`bash tools/import-finales.sh`. Initialisers
are split into small chunks to accommodate the installed ARM64 compiler.

`MEHDOOM_RENDER_ALL=1` checks every campaign map at eight view angles; otherwise
the renderer test uses representative maps. Set `MEHDOOM_RENDER_DUMP` to an
existing directory to export starting-view PNGs without opening a window.

</details>

## Native Ogg Vorbis support — 28 October 2026

Independent `ogg` and `vorbis` Meh modules build without native codecs, DOOM or
GUI/audio hardware dependencies. Ten CC0 fixtures cover mono/stereo, 8/44.1/48/
192 kHz, odd/even floor 0, floor 1, residues 0/1/2, silence, short/long transitions,
packet continuation and EOS trimming. The temporary libvorbis 1.3.7/libogg 1.3.6
oracle agrees on channels, rates and exact frame counts. Worst sample error was
`1.26668e-5`; worst RMS error was `4.19968e-6`, below the required `1e-4`/`1e-5`.
Framing, CRC, truncation, unsupported layouts, allocation limits, invalid audio
codewords, sticky errors, reset and failed reopen checks pass.

All 131 Vorbis entries in the installed external `extras.wad` decoded to their
exact EOS lengths: 1,071,876,927 source frames. Eight disjoint non-audio shards
completed successfully. Proprietary archive data stays outside Git.

Offline native checks pass for bounded buffering, mono rate conversion, stereo
preservation, full-stream looping, pause/resume, volume without restart, stale
worker cancellation, device-engine restart, late-error MIDI fallback and clean
shutdown. Existing MIDI/effect checks and inspector browser/background Play/Stop
checks also pass. Resolver, launch precedence, old settings, soundtrack menu
scrolling, aliases, missing/invalid-track fallback and diagnostic deduplication
are covered by focused checks.

The initial desktop run exposed a shutdown deadlock: a blocking channel receive
could resume the UI coroutine on a worker, leaving AppKit cleanup waiting for the
main thread. A nonblocking completion poll now preserves the caller's OS thread;
regression checks assert main-thread affinity after Stop, source changes and
late-error fallback. Large archive loading also now reads directly into its
bounded destination, retaining the existing short-read fallback.

After those fixes, the native E1M1 run with the Remixed Vorbis soundtrack, effects
and Metal presentation passed the existing strict timing check: 1,049 ticks over
30.004 seconds (34.96 Hz), 1,048 presentations and 53 effect starts, with a clean
window exit. A preceding 15-second run under the parallel decoder load measured
34.82 Hz and narrowly failed that check; the threshold was retained.

During earlier concurrent audio use, the Scarlett USB output stopped while HDMI
and internal output remained functional. Restarting the system audio service
restored playback. The precise device/service interaction was not established;
this is separate from the sampled AppKit shutdown deadlock. Later native checks
ran serially and completed without another system-audio failure.
