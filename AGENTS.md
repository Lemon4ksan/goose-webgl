# Agent instructions for goose-webgl

Compact architecture and workflow rules for working in `goose-webgl`.

## Module map

- [`webgl.goose`](webgl.goose) and [`webgl.build`](webgl.build): package entry (`namespace webgl`) and C11 sidecar build compiling all 5 shims with `-std=c11 -Wall -Wextra -Werror`.
- [`gl/constants.goose`](gl/constants.goose): Khronos WebGL 1.0, WebGL 2.0, and extension constants (605+ enums).
- [`gl/state.goose`](gl/state.goose): `WebGlLimits`, `WebGlContextAttributes`, `WebGlAnglePlatform`, generational handles (`WEBGL_FOREIGN_HANDLE`), SoA resource tables, and `root struct WebGlContext`.
- [`gl/context.goose`](gl/context.goose): context lifecycle (`webgl_create_context`, `webgl_resize`, `webgl_make_current`, `webgl_end_frame`, `webgl_tick_event_loop`, `webgl_destroy_context`), buffers, shaders, programs, VAOs, FBOs, RBOs, draw sandbox validation (feedback-loop, VBO/EBO bounds), and `webgl_read_pixels_rgba`.
- [`gl/pipeline_queries.goose`](gl/pipeline_queries.goose): full WebGL 1.0/2.0 pipeline state, masks, blend/stencil, uniforms, generic vertex attribs, `pixel_storei`, `is_*`, `get_*`, and extension gating.
- [`gl/textures_fbo.goose`](gl/textures_fbo.goose): 2D/3D/compressed/storage/PBO textures, samplers, MRT/MSAA FBOs, `blit_framebuffer`, `clear_buffer*`, `invalidate_*`, `read_pixels`, and `read_pixels_pbo`.
- [`gl/webgl2.goose`](gl/webgl2.goose): indexed buffers, buffer copy/readback, UBO introspection, `vertex_attrib_divisor`, `vertex_attrib_ipointer`, `draw_range_elements`, Query, Sync, and Transform Feedback.
- [`gl/extensions.goose`](gl/extensions.goose): `WEBGL_lose_context`, `WEBGL_multi_draw`, `EXT_disjoint_timer_query_webgl2`, and ANGLE requestable extension activation.
- [`shim/angle_bridge_internal.h`](shim/angle_bridge_internal.h) and `shim/*.c` (`angle_bridge.c`, `bridge_pipeline_queries.c`, `bridge_textures_fbo.c`, `bridge_webgl2.c`, `bridge_extensions.c`): dynamic `LoadLibraryA`/`dlopen` loader for ANGLE (`libEGL` + `libGLESv2`) with zero link-time SDK headers, multi-context auto-`eglMakeCurrent` and display ref-counting, MSAA default FBO + resolve, CPU unpack transforms, and `SoftwareNull` fallback.
- `tests/`: 7 native LIT suites (`just test`).
- `tools/cts/`: Khronos WebGL 1.0/2.0 CTS headless runner (`just cts`), persistent Goose host (`webgl_cts_host.goose`), and `webglreport`-style CLI (`just report`).

## Key invariants

1. Every public GL entry point must gate on `context_ready(ctx)` (initialized and not lost), validate handles/enums/slice bounds/VRAM ceilings before crossing into C, and record sticky errors via `record_gl_error`.
2. Scalar getters (`get_*`) must update `ctx.last_query_ok` (`true` on entry, `false` on error/invalid/context-lost) so JS/WebIDL hosts can distinguish `null` from `0` even when a sticky error is already set.
3. Never pass WebGL-only `pixel_storei` enums (`UNPACK_FLIP_Y_WEBGL`, `UNPACK_PREMULTIPLY_ALPHA_WEBGL`, `UNPACK_COLORSPACE_CONVERSION_WEBGL`) to native GLES; sync them to `BridgeCtx` and run CPU transforms via `webgl_internal_prepare_unpack_pixels_ex`.
4. Keep `shim/*.c` warning-free under `-std=c11 -O2 -Wall -Wextra -Werror` on both GCC and Clang with zero external EGL/GLES headers.
5. In Goose LIT tests, always type `t.run("...") { sub: lit::T& =>` by reference (untyped `{ sub =>` passes by value and drops assertions).
6. Keep `goose-lit sloc . --smells --include-tests` at 0 smells, `goose-lit crap . --threshold 25.0` at 0 panic hazards, and Apache-2.0 SPDX headers on all source files (`python tools/licensing.py --check`).

## Verification commands

```bash
just license-check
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
