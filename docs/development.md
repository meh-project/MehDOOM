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

The native runtime file also contains quit and attract-cycle checks. See its
current function names before selecting a check. `MEHDOOM_NATIVE_MAP` chooses a
map; `MEHDOOM_NATIVE_SECONDS` accepts 10–300 seconds.

Cocoa initialisation failures or missing display-link callbacks prevent native
validation. Repeating headless checks cannot establish successful desktop input,
rendering, shutdown or sustained 35 Hz play.

The current native gameplay, widescreen/full-height view, quit and title-to-demo
checks pass with normal desktop access. Earlier sandboxed Cocoa failures did not
reproduce under those permissions.

## Acceptance still outstanding

Existing checks cover all 68 maps' exit mechanisms, representative menus and
stories, save continuation, and native 35 Hz play at both classic and wide
full-height sizes. They leave two acceptance gaps:

- Complete normal campaign playthroughs. Recorded routes complete 35/36 classic
  Ultimate DOOM maps and 30/32 classic DOOM II maps from normal starts. E3M4,
  MAP09 and MAP20 still lack a completed route; some recordings diverge at
  historical collision side effects. Individual map runs do not establish
  continuous whole-campaign playthroughs or all rerelease variants.
- Extended physical keyboard/mouse play. User playtesting confirms fullscreen
  return, E1M1 secrets and corrected audio compared against videos. A controlled
  native check also confirms measured music/effects and gameplay after five
  fullscreen app switches and an E1M2 transition; longer play remains unverified.

[Verification records](verification.md) retain the detailed historical results,
reference command catalogue and native profiles. Consult them when investigating
a specific discrepancy; they are not the default development checklist.
