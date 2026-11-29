# Development

[Back to the README](../README.md) · [Build guide](building.md)

## Working principles

- Preserve map compatibility, including behaviour on which maps depend.
- Fix real crashes, broken mechanics and usability problems.
- Keep simulation and software rendering independent of AppKit and Metal.
- Prefer existing focused checks. Add test machinery only when it resolves a
  concrete risk that the current checks cannot cover.
- Commit independently verified improvements. Do not infer a complete playable
  delivery from isolated reference samples or short scripted routes.

The pinned Chocolate Doom source is a translation reference. Technical notes and
copyright attribution live in [NOTICE.md](../NOTICE.md). Do not commit IWADs or
modify the original Meh/Gooey repositories.

## Routine verification

Build the affected executable first. Run the existing checks relevant to the
change, rather than the whole reference suite after every edit. Tests remain at
the repository root and should be run there.

```sh
(cd game && mehc build)
mehc test options_test.meh
mehc test settings_test.meh
mehc test menu_test.meh --run testMusicOptionsScroll
```

For IWAD-dependent checks, supply a path explicitly:

```sh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" mehc test view_height_test.meh
MEHDOOM_TEST_IWAD="/path/to/DOOM2.WAD" mehc test campaign_runtime_test.meh
```

Optional full-map route checks accept a manifest containing one external LMP
path per line. They replay normal-start single-player recordings, sample the
software view once per game second, and require an exit. Keep recordings outside
Git:

```sh
MEHDOOM_TEST_IWAD="/path/to/DOOM.WAD" MEHDOOM_ROUTE_MANIFEST="/path/to/routes.txt" mehc test demo_test.meh --run testIWADRecordedMapRoutes
```

`./doom --iwad FILE --check` validates the selected map without a window.
It does not exercise gameplay, native input, Metal presentation or live audio.

## Native checks

Native checks require an active macOS desktop and an awake display. Some create
non-activating windows; performance checks open a focused gameplay window and
play effects/music at low volume. Run only when native behaviour is relevant.

```sh
mehc test canvas_test.meh
MEHDOOM_NATIVE_IWAD="/path/to/DOOM2.WAD" mehc test native_runtime_test.meh --run testNativeRuntimeRate
```

The gallery checks exercise the native folder picker, responsive navigation and
separate launcher/game windows with streamed music shutdown. Supply the rerelease
folder to include the lifecycle and full-resolution artwork checks:

```sh
MEHDOOM_GALLERY_DIRECTORY="/path/to/rerelease" mehc test catalogue_test.meh
MEHDOOM_GALLERY_DIRECTORY="/path/to/rerelease" mehc test gallery_test.meh
```

The native runtime file also contains quit and attract-cycle checks. See its
current function names before selecting a check. `MEHDOOM_NATIVE_MAP` chooses a
map; `MEHDOOM_NATIVE_SECONDS` accepts 10–300 seconds.

Cocoa initialisation failures or missing display-link callbacks prevent native
validation. Repeating headless checks cannot establish successful desktop input,
rendering, shutdown or sustained 35 Hz play.

The current native gameplay, widescreen/full-height view, quit and title-to-demo
checks pass with normal desktop access. Earlier sandboxed Cocoa failures did not
reproduce under those permissions.

## Programmatic acceptance

Existing checks cover all 68 maps' exit mechanisms, representative menus and
stories, save continuation, and native 35 Hz play at both classic and wide
full-height sizes. Normal-start recordings complete all 68 classic maps, and
continuous runs complete all four Ultimate DOOM episodes and the DOOM II campaign
with carried inventory, intermissions and endings.

Some recordings diverge at diagnosed historical collision side effects; an
alternate DOOM II recording completes the campaign and reaches the cast.
Exact demo synchronisation is outside the delivery scope. All 36 rerelease maps
also pass the existing simulation/rendering/save-continuation check at two
skills. Verification records distinguish these checks from normal route runs.

Full manual playthroughs are not required: the user explicitly requested
programmatic evidence of map viability. User playtesting covers E1M1–E1M5,
fullscreen return, secrets and corrected audio. Existing native checks separately
verify measured 35 Hz play, music/effects after five fullscreen switches,
minimise/restore and clean shutdown.

[Verification records](verification.md) retain the detailed historical results,
reference command catalogue and native profiles. Consult them when investigating
a specific discrepancy; they are not the default development checklist.

## Native Vorbis checks

Ogg framing and Vorbis decoding are independent local modules. No native codec
is linked by either executable. Their BSD notices and pinned provenance are in
[ogg](../third-party/ogg/README.md) and [vorbis](../third-party/vorbis/README.md).

```sh
mehc test ogg_test.meh
mehc test vorbis_test.meh
tools/check-vorbis-reference.sh
mehc test music_source_test.meh
mehc test stream_audio_test.meh
```

The reference script requires test-only libvorbis 1.3.7 and libogg 1.3.6. Fixtures
include mono/stereo, odd/even floor 0, floor 1, all residue types, silence,
continued packets, block transitions and granule trimming. Limits, truncation,
CRC, invalid codebooks and unsupported layouts are checked separately.

An optional non-audio check decodes every Vorbis entry in an installed archive:

```sh
MEHDOOM_VORBIS_WAD="/path/to/extras.wad" mehc test vorbis_wad_test.meh
```

For disjoint parallel runs, set `MEHDOOM_VORBIS_SHARDS=N` (1–16) and run one
process for each `MEHDOOM_VORBIS_SHARD` from 0 to N−1. Proprietary input stays
outside Git. Native runtime checks accept `MEHDOOM_NATIVE_SOUNDTRACK=1`, `2` or
`3` for Original, Remixed or Custom. Run native checks serially when other audio
applications share the output interface.
