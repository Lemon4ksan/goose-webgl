# Contributing to goose-webgl

This document covers architectural invariants, repository layout, and testing
workflows for `goose-webgl`.

## Architectural invariants

`goose-webgl` is a sandboxed WebGL 1.0 and WebGL 2.0 runtime written in
[Goose](https://github.com/aardappel/goose) with a C11 dynamic ANGLE bridge.
Contributions must follow five rules:

1. Enforce fail-closed handle, bounds, and VRAM ceilings before crossing the FFI
   boundary. Every WebGL object handle uses generational encoding
   (`(gen << 16) | (slot_index + 1)`) so stale, deleted, or foreign handles are
   rejected with `GL_INVALID_OPERATION` rather than reaching ANGLE.
2. Track buffer, texture, renderbuffer, and framebuffer byte allocations against
   `WebGlLimits.max_vram_bytes` using overflow-safe helpers (`vram_can_replace`
   and `vram_apply_replace`). Reject allocations above the ceiling with
   `GL_OUT_OF_MEMORY` before allocating native storage.
3. Validate draw calls, slice lengths, pixel unpack dimensions, feedback loops,
   and EBO index ranges before dispatching to the C bridge. Never panic on
   untrusted WebGL call sequences or malformed shader source.
4. Keep the C11 bridge free of link-time EGL or GLES SDK header dependencies.
   Load `libEGL` and `libGLESv2` dynamically at runtime (`LoadLibraryA` /
   `dlopen`), and keep `SoftwareNull` deterministic when ANGLE libraries are
   absent.
5. Keep every C translation unit in `shim/` compiling with zero warnings under
   `-std=c11 -O2 -Wall -Wextra -Werror` on both GCC and Clang.

## Prerequisites

- Goose compiler `v2026.4+` on `PATH`.
- GCC 14+ (MinGW-w64 on Windows, native GCC on Linux) or Clang 18+.
- `goose-lit v0.1.0+` on `PATH` for LIT test suites, SLOC/smell checks, and
  G-CRAP complexity gating.
- Python 3.10+ for `tools/licensing.py`.
- Node.js 20+ or Bun (optional) for `tools/cts/run_khronos_cts.mjs`.
- `just` (optional) for running recipes from [`justfile`](justfile).

## Repository layout

```text
goose-webgl/
├── docs/             # Architecture and conformance documentation
├── examples/         # Standalone sample programs (triangle.goose)
├── gl/               # Goose WebGL 1.0/2.0 runtime (constants, state, context, pipeline, textures/FBO, webgl2, extensions)
├── shim/             # C11 dynamic ANGLE/EGL/GLES bridge and SoftwareNull fallback
├── tests/            # 7 native goose-lit verification and conformance suites
├── tools/            # SPDX header checker, Windows no-AVX wrapper, and Khronos CTS harness
├── webgl.build       # Goose build sidecar for shim compilation and platform flags
└── webgl.goose       # Package entrypoint (`namespace webgl;`)
```

## Development and testing workflow

### 1. Typecheck and native LIT tests

Run typechecking across the package and test suites, then run all 7 LIT suites:

```bash
just check
just test
```

Run a single LIT suite by passing its path:

```bash
just test tests/webgl_test.goose
```

Live GPU tests in `tests/webgl_angle_live_test.goose`,
`tests/webgl_extensions_hardening_test.goose`, and
`tests/webgl_conformance_stand_test.goose` use `vendor/angle/` when present and
skip live GPU cases otherwise. All `SoftwareNull` tests run without a GPU.

### 2. C11 shim compilation

Verify all five `shim/*.c` files compile cleanly under strict C11 warnings:

```bash
just shims
```

### 3. Static quality gates

Check for code smells and panic/complexity hazards (`ceiling = 25.0` in
`.litconfig`):

```bash
goose-lit sloc . --smells --include-tests
goose-lit crap . --threshold 25.0
```

### 4. Capability report and Khronos CTS

Print backend capabilities and limits:

```bash
just report
```

Run the Khronos WebGL 1.0 and 2.0 CTS harness (uses `vendor/angle` by default,
or pass `--software` to run against `SoftwareNull`):

```bash
just cts
just cts-webgl1
just cts-webgl2
node tools/cts/run_khronos_cts.mjs --software --filter gl-initial-state
```

### 5. Formatting and license headers

Format all `.goose` files and verify Apache-2.0 SPDX headers before committing:

```bash
goose format .
goose format --check .
goose format --check examples/triangle.goose tools/cts/webgl_report.goose tools/cts/webgl_cts_host.goose
python tools/licensing.py --check
```

If new files are missing SPDX headers, run `python tools/licensing.py --fix`.

## Coding standards

### C11 shims and extern declarations

C11 bridge translation units reside in `shim/`. Register any new C source files
across Windows, Linux, and macOS in [`webgl.build`](webgl.build).

Declare extern symbols in Goose using the postfix symbol syntax:

```goose
extern fn native_probe_angle(lib_dir: const u8[:]) -> i32 = "webgl_bridge_probe_angle";
```

Validate every incoming slice (`len >= 0`, non-NULL when `len > 0`) at the C
boundary using the helpers in `shim/angle_bridge_internal.h`.

## Pull request checklist

- [ ] `just check` passes with zero type errors.
- [ ] `just shims` passes with zero warnings under `-std=c11 -O2 -Wall -Wextra -Werror`.
- [ ] `just test` passes all 7 LIT suites.
- [ ] `goose-lit sloc . --smells --include-tests` reports 0 smells and
      `goose-lit crap . --threshold 25.0` reports 0 violations.
- [ ] All modified `.goose` files pass `goose format --check`.
- [ ] `python tools/licensing.py --check` passes with 0 violations.
- [ ] Handle validation, slice bounds checks, and `WebGlLimits` VRAM accounting
      are preserved on any new or modified API path.
- [ ] Commit messages follow Conventional Commits (`feat:`, `fix:`, `refactor:`,
      `perf:`, `style:`, `test:`, `chore:`).
