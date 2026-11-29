# TODO

## Verification

- Verify the Windows amd64 build and desktop behaviour on native Windows.
  See [the Meh 0.81.2 retest](docs/verification.md#meh-0812-retest).
- Retest static Windows desktop archives after Meh handles the unwind
  COFF COMDAT in [the compiler-rt division probe](docs/verification.md#static-windows-link-probe).
- Verify fully static packaging on Linux ARM64 and FreeBSD with SDKs that
  provide the static desktop archives and their transitive dependencies.
- Retest FreeBSD amd64 native builds and desktop acceptance after fixing Meh
  coroutine cancellation lowering. See the [FreeBSD verification record](docs/verification.md#freebsd-desktop-backend).
- Investigate the opaque masked-wall pixel assertion in `testPortalRender`.
- Investigate `testTitlePresentation`’s initial-pistol pixel assertion with the rerelease DOOM WAD. It also fails on the unchanged application baseline; see [verification records](docs/verification.md).
