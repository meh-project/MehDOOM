# Checked Ogg framing

Reusable container module, independent of Vorbis and audio hardware. Construct
`new ogg.PacketReader(encoded, packetLimit)` and call `Next()` for a bounded
packet, explicit EOS and error. `Granule` and `EOS` describe the returned packet;
`Granule == -1` means no granule was assigned to that packet.

Checks capture pattern, version, CRC, serial/sequence, continuation and EOS.
Rejects chained and multiplexed streams. Does not interpret packet payloads.
The default packet limit is 16 MiB. Input must remain immutable.

Translated from Xiph libogg 1.3.6 framing/bitwise decoding. BSD-3-Clause; see
[COPYING](COPYING). Source archive and pinned SHA-256 are recorded in
[Vorbis provenance](../vorbis/README.md#pinned-provenance).
