# Vorbis fixtures

All waveforms and handcrafted packets are dedicated to the public domain (CC0).
They contain generated tones, an impulse and silence; no game or third-party
recordings. `../c_vorbis_fixtures.c` generates mono (8 kHz), stereo (48 kHz),
silence (192 kHz) and continued (44.1 kHz, >64 KiB comment) fixtures with pinned
libvorbis 1.3.7/libogg 1.3.6. Tones exercise short/long block transitions.
`../c_vorbis_modes.c` constructs floor 0/residue 0, floor 0/residue 2,
floor 1/residue 0 and floor 1/residue 1 streams. Their EOS granule trims 13 frames.
The oracle reads these through libvorbis independently of the Meh implementation.

`floor0-even.ogg` covers even floor-0 order (two coefficients) with residue 1;
the other floor-0 fixtures use odd order. The optional final generator argument
selects floor-0 order.
`floor1-leading.ogg` groups the first two audio packets on one page with an
initial granule offset, trimming 16 leading frames as well as the final 13.
The optional argument following order selects that initial trim.
