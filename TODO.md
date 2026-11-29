# TODO

## Verification

- Retry the Windows SDL port after Meh supports the required Win64 C bridge.
  See [Windows amd64 feasibility](docs/verification.md#windows-amd64-feasibility-29-november-2026).
- Retest FreeBSD amd64 native builds and desktop acceptance after fixing Meh
  coroutine cancellation lowering. See the [FreeBSD verification record](docs/verification.md#freebsd-desktop-backend).
- Investigate the opaque masked-wall pixel assertion in `testPortalRender`.
- Investigate `testTitlePresentation`’s initial-pistol pixel assertion with the rerelease DOOM WAD. It also fails on the unchanged application baseline; see [verification records](docs/verification.md).
