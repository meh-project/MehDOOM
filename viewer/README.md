# WAD viewer

Build only the viewer from this directory:

```sh
mehc build
./wadinspect --iwad "/path/to/DOOM.WAD"
```

Omit `--iwad` to choose a file in the graphical browser. Shared sources remain in
the parent workspace.

See the [viewer guide](../docs/playing.md#wad-viewer) and
[build guide](../docs/building.md).

Vorbis I mono/stereo entries have Play/Stop previews, source-rate/channel details
and granule-derived duration. Playback continues in the background. Ogg exports
preserve the original bytes, including malformed or unsupported streams. FLAC
and WAV remain export-only. Ogg framing and Vorbis decoding are independent Meh
modules; see [decoder provenance](../third-party/vorbis/README.md).
