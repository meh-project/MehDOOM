# GUI compiler reproducers

Standalone compiler reproducers are retained as regression examples.

The original failures pass after the compiler repair, checked on
2 October 2026 under 20-second external timeouts:

- `float_field.meh`: assigning an integer literal to a floating-point field
  now compiles successfully and prints `30`.
- `deinit_call.meh`: calling an instance method on `self` from `deinit` now
  finishes normally after printing `leaving scope`.

`class_identity.meh` and `struct_method.meh` now pass after the compiler repair.
They remain as regression examples. `weak_interface.meh` is a passing reduction,
not a confirmed compiler bug. `qualified_init.meh` is a historical native example;
its parent-relative native asset path is rejected by the current compiler. A
qualified fallible constructor and the application constructor with a valid native
asset path have been checked separately: the standalone constructor runs
successfully, and the application constructor passes LLVM IR generation.

Run these programs individually under bounded external timeouts. They are not
GUI acceptance tests.

`freebsd_window_open/` uses a C function that returns a synthetic window
handle. The FreeBSD amd64 compiler rejects its two-result constructor
assignment during coroutine cancellation lowering. See the
[FreeBSD verification record](../../docs/verification.md#freebsd-desktop-backend).

`windows_static_comdat/` calls a compiler-rt division routine from C. It
isolates the Windows PE link failure encountered with the static MSYS2
libraries. See the [static Windows link probe](../../docs/verification.md#static-windows-link-probe).

Further issues are reproduced in `indexed_interface.meh`,
`weak_interface_store.meh`, `constructor_float.meh`, `interface_native.meh` and
`interface_slice.meh`; see
[the current report](../../compiler.md).
The GUI uses explicit sharing for indexed interface values and weak concrete
owner references in its behaviour objects to avoid these failures.
