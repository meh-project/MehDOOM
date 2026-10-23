# PNG decoder

Copied from Meh v0.72.3's `stdlib/png`, under its MIT licence. Gooey imports
this local package so PNG loading works without changing the installed compiler.

The functional change is in `core.meh`: `pngFile` is a class rather than a struct.
The original struct stalls while initialising or copying its owned list and
metadata fields on the current toolchain. Using a reference container preserves
the decoder's parsing, pixel conversion and allocation limits.

The local module is named `canvaspng` to avoid resolving functions from Meh's
shared PNG library. Three existing raw-memory helpers have explicit `@unsafe`
annotations, as required for a project module.

Backport that declaration change to Meh's `stdlib/png/core.meh`. The existing
PNG, metadata and APNG checks pass against this copy. Remove this local package
only after the installed Meh decoder includes the fix.
