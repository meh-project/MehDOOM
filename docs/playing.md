# Playing and inspecting WADs

[Back to the README](../README.md)

## Start a game

```sh
./doom
```

On first run, select the folder containing your WADs. The gallery scans that
folder’s immediate contents and shows DOOM Shareware, Registered DOOM, Ultimate
DOOM and DOOM II. Expansions and resource archives are omitted. The complete
title artwork uses each WAD’s palette; missing artwork gets a labelled card.
The gallery is silent and remembers its folder and last successfully opened file.

Use arrows and Enter, or click a card to play. Scroll when needed; narrow windows
use one column. **Change Folder** (or F) opens the native folder picker; cancelling
keeps the current gallery. Errors remain on screen so you can choose another
file or folder. Selecting a card closes the large launcher window and opens the
regular game window, using that WAD’s saved fullscreen setting. The in-game menus
remain unchanged; Quit exits the application.

Use `./doom --iwad FILE` to bypass the gallery. Other argument combinations
continue to require `--iwad`; `--help` is independent.

Selecting a game shows the title and then cycles through the supplied recordings.
Open the menu and choose New Game, an episode where applicable, and a skill.
Nightmare asks for confirmation. An explicit warp starts a playable map directly:

```sh
./doom -i "/path/to/DOOM.WAD" --skill 3 --warp 1 1
./doom -i "/path/to/DOOM2.WAD" --skill 3 --warp 1
```

Add `--nomonsters` to explore without map-spawned monsters, including lost souls.
Keys, pickups, barrels and decorations remain. `--fast` accelerates monster
attacks and fireballs; `--respawn` enables corpse respawning on any skill.

These launch preferences survive restarts, map changes and save loads. Loading
retains the saved actors. Attract recordings use their own sessions and cannot
be controlled or saved.

## Gameplay controls

| Control | Action |
| --- | --- |
| WASD | Move and strafe |
| Up/Down | Move forwards/backwards |
| Left/Right | Turn |
| Option + Left/Right | Strafe |
| Mouse | Turn and, with free look enabled, look up/down |
| Home (Fn + Left on compact keyboards) | Centre vertical look |
| Left mouse button or Control | Fire |
| Mouse wheel | Cycle owned weapons; automap uses it to zoom |
| E or Space | Use doors and switches |
| Shift | Run; walk when Always Run is enabled |
| 1–7 | Select weapons; 1 and 3 cycle their alternatives |
| 8 / 9 | Select chainsaw / super shotgun directly |
| Tab | Open or close automap |
| Escape | Open menu and release mouse capture |
| P or F15/Pause | Pause or resume |
| Enter | Recall the last HUD message; restart after death |
| E or Space after death | Restart the map |
| `+` or `=` / `−` | Hide / restore the status bar |

Click the gameplay view to capture the pointer. This click is consumed rather
than firing. Focus changes and fullscreen transitions release capture; click
again to resume looking around. Close the window or use Command-Q on macOS
or Ctrl-Q on Linux, FreeBSD and Windows to quit. On macOS, Command-M minimises
a windowed game and Command-H hides the application. Returning leaves mouse
capture released until you click the gameplay view.

## Menus and shortcuts

Use Up/Down to select, Left/Right or Enter to change a setting, and Escape or
Backspace to return. Mouse selection works too. Letters cycle through matching
items; 1–6 select save/load slots.
Read This! opens the original help artwork from the main menu; F1 opens it directly.
Options → End Game returns to the title after confirmation, just like F7.

| Key | Action |
| --- | --- |
| F1 | Help screens from the IWAD |
| F2 / F3 | Save / load menu |
| F4 | Sound and music options |
| F6 / F9 | Quicksave / quickload |
| F7 | End game confirmation |
| F8 | Toggle HUD messages |
| F10 | Quit confirmation |
| F11 | Cycle gamma correction |

Menus pause a live level. Intermissions, finales and attract recordings continue
behind menus. Explicit Pause also pauses music. Focus loss suspends play and
releases held controls.

## View and audio options

| Setting | Behaviour |
| --- | --- |
| Free Look / Invert Mouse / Sensitivity | Configure mouse movement |
| Always Run | Run by default; hold Shift to walk |
| Fullscreen | Toggle the native window mode |
| Widescreen | Expand horizontal coverage to fill a wide display |
| Field of View | 90–160° in five-degree steps, measured at classic 4:3 |
| Status Bar | Reserve the bottom 32 rows, or use the full-height 3D view |
| Show FPS | Display the rate of presented frames |
| Messages / Gamma | Toggle messages and adjust brightness |
| Sound Volume / Music Volume | Adjust independently; zero mutes |
| Soundtrack | Classic, Original, Remixed or Custom; changes apply immediately |

HUD, menus and weapon artwork keep their proportions in widescreen. The automap
always retains its status bar, and `+`/`−` zoom it instead of resizing the view.

Both backends play sound effects, looping MIDI scores and streamed Vorbis
music. The SDL backend uses FluidSynth for MIDI. Linux and FreeBSD search the
system SoundFont directories for a General MIDI bank. On FreeBSD, the
`fluid-soundfont` package provides `/usr/local/share/sounds/sf2/FluidR3_GM.sf2`.
On Windows, set `MEHDOOM_SOUNDFONT` to select a General MIDI bank. The same
variable overrides automatic discovery on Linux and FreeBSD. An audio-device
failure is reported while allowing the game to continue.

The current FreeBSD Meh runtime defaults to one scheduler worker. Start either
executable with `MEHPROCS=2` to stream Vorbis music.

Classic uses IWAD `D_` scores and remains the default, including for old settings.
Original selects external `O_` tracks, Remixed selects `H_`, and Custom selects
external `D_`. The game discovers `extras.wad` beside the IWAD when an alternate
soundtrack is needed. Use `--music-wad FILE` to choose another archive (and
initially select Original), or `--music-prefix D_`, `O_` or `H_` to override the
saved choice at launch. A prefix without a path uses discovered `extras.wad`.
Later menu changes take effect immediately and save normally.

Replacements resolve by exact name first, then aliases whose original IWAD scores
are byte-identical. Missing, unsupported or corrupt tracks fall back to the IWAD
score with a diagnostic. Music cheats use the selected soundtrack. Vorbis I
mono/stereo at 8–192 kHz is supported. Music loops the complete stream; tagged
loop regions, arbitrary seeking, FLAC playback and WAV music playback are deferred.

## Automap

The world continues running while the map is open. Explored walls appear as you
see them; the computer area map reveals unexplored walls.

| Control | Action |
| --- | --- |
| `+` / `−`, mouse wheel | Zoom |
| F | Toggle following the player |
| Arrows with following off | Pan |
| G | Toggle grid |
| 0 | Show the complete map |
| M / C | Place / clear marks |
| WASD | Continue moving the player |

Marks cycle through 0–9 and are stored in saves. Escape opens the menu.

## Saving and preferences

Save Game and Load Game provide six local slots. Select a save slot, enter a name
of up to 23 characters, then press Enter. Escape cancels editing. Saving an
occupied slot replaces it; quicksave keeps the chosen slot’s name.

Saving is available during a live map, including after death. Loading is also
available from the title screen. A loaded dead player still needs Enter or E to
restart. Quicksave/quickload ask for confirmation and identify the selected save.

| Data | Path under the MehDOOM preferences directory |
| --- | --- |
| Launcher folder and selection | `launcher.json` |
| Preferences | `<IWAD identity>/settings.cfg` |
| Saves | The `saves/` directory beside that IWAD’s preferences |

The preferences directory is `~/Library/Application Support/MehDOOM` on
macOS. On Linux and FreeBSD it is `$XDG_CONFIG_HOME/MehDOOM`, with
`~/.config/MehDOOM` as the default. On Windows it is `%APPDATA%\MehDOOM`,
with `%USERPROFILE%\AppData\Roaming\MehDOOM` as the fallback.

Settings and saves are written atomically. Damaged or mismatched saves report an
error and leave the current game intact. Saves use MehDOOM’s own versioned format;
Chocolate Doom save files are not interchangeable.

Loading retains your current settings. Saved vertical look is restored when free
look is enabled; otherwise the view returns to the horizon.

Start directly from a saved slot with `./doom --iwad FILE --loadgame 1` (or
`-l 1`). Slots are numbered 1–6, matching the menu. Loading uses that IWAD's
local saves and reports failures before opening a window.
Combine it with gameplay flags, but omit `--warp`, `--skill` and `--check`:
the saved game supplies its own map and skill.

## Cheats

Type cheats during gameplay. Player and music cheats are disabled on Nightmare;
map warping and automap reveal remain available.

| Cheat | Effect |
| --- | --- |
| `iddqd` | God mode |
| `idfa` / `idkfa` | Armour and ammunition / also keys |
| `idspispopd` (DOOM), `idclip` (DOOM II) | Noclip |
| `idbehold` then V/S/I/R/A/L | Invulnerability, berserk, invisibility, suit, map or light |
| `idchoppers` | Chainsaw |
| `idmypos` | Position and angle |
| `idmus` plus two digits | Select music |
| `idclev` plus episode/map or a two-digit DOOM II map | Warp with fresh gear |
| `iddt` with automap open | Cycle normal, all walls, walls plus things |

God and noclip persist across normal map changes and saves; a new game clears
them. Music selection resets on the next level. Unavailable data reports an error
without replacing the current game.

## WAD viewer

```sh
./wadinspect
./wadinspect --iwad "/path/to/DOOM.WAD"
```

Use Open, or paste a path and press Return. Search by lump name. Duplicate names
remain separate entries with their original indices and offsets.

- Preview patches, flats, palettes, light maps, textures and classic maps.
- Use Textures for composite walls, Palette to cycle PLAYPAL, and Hex for bytes.
- Select DOOM sound, MUS/MIDI music or supported Vorbis and click Play; Stop silences it.
- Vorbis previews show source channels, sample rate and duration, and continue in the background.
- FLAC and WAV entries remain export-only. Malformed or unsupported Ogg remains available for raw export.
- Export previews as PNG, WAV or MIDI, or export the exact raw lump bytes.
  Raw audio exports use `.mus`, `.mid`, `.ogg`, `.flac` or `.wav` when recognised;
  other raw lumps use `.lmp`. MUS preview exports are converted to MIDI.

WADs without PLAYPAL use a labelled greyscale preview. The viewer reads IWADs and
PWADs up to 1 GiB without modifying them; exports use a separate save dialogue
and atomic replacement.
