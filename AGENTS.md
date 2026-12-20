# Agent instructions for goose-webgl

Compact architecture and workflow rules for working in `goose-webgl`.

## Module map

- [`webgl.goose`](webgl.goose) and [`webgl.build`](webgl.build): package entry (`namespace webgl`) and C11 sidecar build compiling all 5 shims with `-std=c11 -Wall -Wextra -Werror`; `exclude = ["scratch", "vendor", "tools", "examples"]` (note: `tests` is not excluded).
- [`gl/constants.goose`](gl/constants.goose): Khronos WebGL 1.0, WebGL 2.0, and extension constants (605+ enums).
- [`gl/state.goose`](gl/state.goose): `WebGlLimits`, `WebGlContextAttributes`, `WebGlAnglePlatform`, generational handles (`WEBGL_FOREIGN_HANDLE`), SoA resource tables, and `root struct WebGlContext`.
- [`gl/context.goose`](gl/context.goose): context lifecycle (`webgl_create_context`, `webgl_resize`, `webgl_make_current`, `webgl_end_frame`, `webgl_tick_event_loop`, `webgl_destroy_context`), buffers, shaders, programs, VAOs, FBOs, RBOs, draw sandbox validation (feedback-loop, VBO/EBO bounds), and `webgl_read_pixels_rgba`.
- [`gl/pipeline_queries.goose`](gl/pipeline_queries.goose): full WebGL 1.0/2.0 pipeline state, masks, blend/stencil, uniforms, generic vertex attribs, `pixel_storei`, `is_*`, `get_*`, and extension gating.
- [`gl/textures_fbo.goose`](gl/textures_fbo.goose): 2D/3D/compressed/storage/PBO textures, samplers, MRT/MSAA FBOs, `blit_framebuffer`, `clear_buffer*`, `invalidate_*`, `read_pixels`, and `read_pixels_pbo`.
- [`gl/webgl2.goose`](gl/webgl2.goose): indexed buffers, buffer copy/readback, UBO introspection, `vertex_attrib_divisor`, `vertex_attrib_ipointer`, `draw_range_elements`, Query, Sync, and Transform Feedback.
- [`gl/extensions.goose`](gl/extensions.goose): `WEBGL_lose_context`, `WEBGL_multi_draw`, `EXT_disjoint_timer_query_webgl2`, and ANGLE requestable extension activation.
- [`shim/angle_bridge_internal.h`](shim/angle_bridge_internal.h) and `shim/*.c` (`angle_bridge.c`, `bridge_pipeline_queries.c`, `bridge_textures_fbo.c`, `bridge_webgl2.c`, `bridge_extensions.c`): dynamic `LoadLibraryA`/`dlopen` loader for ANGLE (`libEGL` + `libGLESv2`) with zero link-time SDK headers, multi-context auto-`eglMakeCurrent` and display ref-counting, MSAA default FBO + resolve, CPU unpack transforms, and `SoftwareNull` fallback.
- [`tools/licensing.py`](tools/licensing.py), [`tools/logbook.py`](tools/logbook.py), and [`tools/gcc_noavx.cmd`](tools/gcc_noavx.cmd): SPDX checker, `docs/internals.md` generator/checker, and Windows gcc wrapper.
- [`docs/architecture.md`](docs/architecture.md), [`docs/conformance_matrix.md`](docs/conformance_matrix.md), and [`docs/internals.md`](docs/internals.md): architecture, CTS matrix, and generated logbook index.
- `tests/`: 7 native LIT suites (`just test`).
- `tools/cts/`: Khronos WebGL 1.0/2.0 CTS headless runner (`just cts`), persistent Goose host (`webgl_cts_host.goose`), and `webglreport`-style CLI (`just report`).

No parallel vertical slice exists here: `WebGlContext` already owns all 11 generational slot tables with zero Goose globals, pre-bridge validation, and the Khronos CTS oracle.

## Key invariants

1. Every public GL entry point must gate on `context_ready(ctx)` (initialized and not lost), validate handles/enums/slice bounds/VRAM ceilings before crossing into C, and record sticky errors via `record_gl_error`.
2. Scalar getters (`get_*`) must update `ctx.last_query_ok` (`true` on entry, `false` on error/invalid/context-lost) so JS/WebIDL hosts can distinguish `null` from `0` even when a sticky error is already set.
3. Never pass WebGL-only `pixel_storei` enums (`UNPACK_FLIP_Y_WEBGL`, `UNPACK_PREMULTIPLY_ALPHA_WEBGL`, `UNPACK_COLORSPACE_CONVERSION_WEBGL`) to native GLES; sync them to `BridgeCtx` and run CPU transforms via `webgl_internal_prepare_unpack_pixels_ex`.
4. Keep `shim/*.c` warning-free under `-std=c11 -O2 -Wall -Wextra -Werror` on both GCC and Clang with zero external EGL/GLES headers.
5. In Goose LIT tests, always type `t.run("...") { sub: lit::T& =>` by reference (untyped `{ sub =>` passes by value and drops assertions).
6. Keep `goose-lit sloc . --smells --include-tests` at 0 smells, `goose-lit crap . --threshold 25.0` at 0 panic hazards, `python tools/logbook.py --check` clean, and Apache-2.0 SPDX headers on all source files (`python tools/licensing.py --check`).

## Logbook annotation contract

- Tags in `.goose`/`.c`/`.h`: `// Defense(<class>):`, `// Invariant(<ref>):`, `// Quirk(<peer/OS>):` with reason >= 15 chars and `Cost:` (or `Without this:`/`If removed:`/`Removing:`) clause >= 15 chars.
- ASCII diagrams must start in lines 1-80 using titled `// === <title> ===` fences.
- No Go-style `if/else` narration, no AI buzzwords, no `TODO`/`FIXME`/`HACK`/`XXX`.
- After editing annotations, run `just logbook` and verify `just logbook-check`.

## Known traps and latent risks

- **Global SoftwareNull UBO table**: `g_sw_ubo_bindings` and `g_sw_ubo_next_evict` (`shim/bridge_webgl2.c:94-95`) are process-global rather than per-`BridgeCtx`; round-robin eviction lets one context drop another's bindings.
- **Single-threaded C context table**: `g_ctxs` and `g_ctx_gen` (`shim/angle_bridge.c:13-14`) carry no mutex while `g_current_angle_handle` is thread-local.
- **Skips and CTS runner**: native ANGLE tests call `lit::skip(...)` when `vendor/angle` DLLs are absent. `tools/cts/run_khronos_cts.mjs` reports skipped sub-checks loudly and supports `--fail-on-skip` (default off for headless CI lacking ANGLE).
- **CI gaps**: CI does not run `ruff` on `tools/`. `tools/gcc_noavx.cmd` invokes `gcc` directly without `clutch`.
- **Temp shim objects**: `just shims` uses `mktemp -d` / GUID temp dir; override with `SHIM_TMPDIR` if inspecting `.o` files.
- **No `sloc` baseline file**: `.litconfig` does not pin `.lit/sloc-baseline`.

## Agent rules

- Do not rename existing public APIs without explicit user approval.
- Do not delete existing test files until consolidated replacement suites pass.
- Do not silence or hide `SKIP`s; pass `--fail-on-skip` when validating full coverage.
- Do not modify unrelated files or silently fix out-of-scope latent bugs; flag them.
- For heavy builds/tests, offload via `laptop-run` after checking `laptop-run --status` (`-j 4` max on shared runs; `-j 2` if other Goose PIDs are active).

## Verification commands

```bash
just license-check
just logbook-check
node --check tools/cts/run_khronos_cts.mjs
just fmt-check
just check
just shims
just sloc
just crap
just test
just example
just report
just cts
```
