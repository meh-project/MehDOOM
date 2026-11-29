# Native Meh Vorbis decoder

Local module with no native codec, GUI or hardware dependencies. Supports Vorbis I
mono/stereo at 8–192 kHz, floor 0/1 and residue 0/1/2. Chained, multiplexed and
multichannel streams are rejected. Input bytes must remain immutable.

Construct `new vorbis.Decoder(data)`, inspect `Info` (channels, rate and exact
frame count), then call `Read()` for interleaved `float32` PCM, EOS and error.
Errors are sticky until `Reset()`. Reset preserves setup and returns to the
beginning. No whole-track PCM cache is used. `Open(data, packetLimit, memoryLimit)`
accepts lower limits than the defaults: 16 MiB per packet, 64 MiB working memory
excluding encoded input. Reservations account conservatively for growing arrays,
setup and bounded packet/block/FFT scratch before allocation.

Framing, setup, codebooks, floor/residue synthesis and coupling are translated
from Xiph's BSD sources. The inverse MDCT uses an unnormalised radix-2 FFT with
pre/post rotations. Granules trim initial padding and the final block.

## Pinned provenance

| Upstream archive | SHA-256 |
| --- | --- |
| [libvorbis 1.3.7](https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.xz) | `b33cc4934322bcbf6efcbacf49e3ca01aadbea4114ec9589d1b1e9d20f72954b` |
| [libogg 1.3.6](https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz) | `5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061` |

References: `libvorbis/lib/{info,sharedbook,codebook,floor0,floor1,res0,mapping0,
block,lsp,mdct}.c`, `libogg/src/{framing,bitwise}.c`. Retained BSD notices are in
[COPYING](COPYING) and [Ogg COPYING](../ogg/COPYING).

## Verification

`mehc test vorbis_test.meh` checks redistributable fixtures, framing and limits.
`tools/check-vorbis-reference.sh` requires test-only libvorbis 1.3.7, libogg 1.3.6
and pkg-config. It builds a temporary C oracle and requires identical source
format/frame count, maximum absolute error ≤ 1e-4 and RMS error ≤ 1e-5.
