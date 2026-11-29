# Source provenance

MehDOOM is a translation of Chocolate Doom 3.1.1, pinned to
`410d96855b5df5410ff591a90efeafa889119224`:
https://github.com/chocolate-doom/chocolate-doom

Translated engine code is distributed under the GNU General Public License,
version 2 or later; see LICENSE. Original engine copyright belongs to
Id Software, Inc. (1993–1996), Simon Howard and the Chocolate Doom contributors.
Individual translated modules identify their source files. MehDOOM modifications
and translations date from 2026. No game data is included.

The local Gooey framework was copied, without its demo or build products, from
revision `c8bd03c6b5c2ab01781b668fcde8d14cea78a613` on 23 October 2026.
The copied directories are `window/`, `gui/`, `canvaspng/`, and framework tests.
The upstream framework documentation is retained as `tests/GOOEY.md`.
Gooey is by Ronny Bangsund. Its root has no licence declaration; this copy
retains the original sources and does not assign them a new licence.
`canvaspng/LICENSE` retains its original MIT licence and copyright notice.
The local canvas copy adds reusable RGBA updates, explicit per-draw sampling
and keyboard handling for canvas controls. Local window extensions provide
relative mouse capture, pointer restoration and fullscreen controls.
The window event interface adds modifier-key changes as event 15 and relative
motion as event 16, preserving the existing event numbers.

The C reference source copy in `reference/` is unmodified, excluded from Git and
used only for translation and comparison. The running game must not link the
C gameplay or renderer implementations.

The independent `ogg` container and `vorbis` decoder modules translate decoding
algorithms from Xiph libogg 1.3.6 and libvorbis 1.3.7. Their BSD notices are retained
in `third-party/ogg/COPYING` and `third-party/vorbis/COPYING`. Pinned source
archive hashes and translation references are in `third-party/vorbis/README.md`.
Native Xiph libraries are test oracles only and are not linked by either
application. Synthetic audio fixtures are CC0.
