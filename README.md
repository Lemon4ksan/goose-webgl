# goose-webgl

Sandboxed WebGL 1.0 and WebGL 2.0 runtime (`namespace webgl;`) for Goose.
Uses a C11 runtime bridge to dynamically load ANGLE (`libEGL` + `libGLESv2`)
with zero link-time SDK or header dependencies, and falls back to an in-memory
deterministic software backend when ANGLE shared libraries are unavailable.

## Architecture

- [`webgl.goose`](webgl.goose) and [`webgl.build`](webgl.build):
  package entry point and build sidecar compiling all five `shim/*.c` bridge
  translation units.
- [`gl/constants.goose`](gl/constants.goose): Khronos WebGL 1.0, WebGL 2.0, and
  extension numeric `const` definitions.
- [`gl/state.goose`](gl/state.goose): `WebGlLimits` fail-closed ceilings,
  `WebGlContextAttributes`, `WebGlAnglePlatform`, `WebGlError`, `WebGlBackend`,
  `WebGlActiveBackend`, generational handle encoding, SoA resource slot tables,
  `root struct WebGlContext`, handle lookups, and shared enum/size validators.
- [`gl/context.goose`](gl/context.goose): context lifecycle
  (`webgl_create_context`, `webgl_resize`, `webgl_make_current`,
  `webgl_end_frame`, `webgl_destroy_context`), core buffers, shaders, programs,
  textures, samplers, VAOs, FBOs, RBOs, draw commands with feedback-loop and
  EBO max-index VBO bounds checks, sticky `get_error` with WebGL context-loss
  semantics, and `webgl_read_pixels_rgba`.
- [`gl/pipeline_queries.goose`](gl/pipeline_queries.goose) and
  [`shim/bridge_pipeline_queries.c`](shim/bridge_pipeline_queries.c):
  color/depth/stencil masks, blending, stencil operations, rasterization state,
  pixel store parameters (`UNPACK_FLIP_Y_WEBGL`,
  `UNPACK_PREMULTIPLY_ALPHA_WEBGL`), shader/program operations and reflection,
  WebGL 1.0 and 2.0 uniforms, generic vertex attributes, `is_*` predicates,
  extension-gated `get_*` state/object queries, context attributes/loss, and
  `get_extension` / `get_supported_extensions`.
- [`gl/textures_fbo.goose`](gl/textures_fbo.goose) and
  [`shim/bridge_textures_fbo.c`](shim/bridge_textures_fbo.c):
  2D/3D/array/compressed/copy/immutable texture storage with CPU pixel unpack
  transforms, PBO-offset texture uploads, sampler parameters and getters
  (including `EXT_texture_filter_anisotropic`), multisample renderbuffers,
  internalformat queries, MRT `draw_buffers`/`read_buffer`, `blit_framebuffer`,
  `clear_buffer*`, `invalidate_*framebuffer`, and general `read_pixels` /
  `read_pixels_pbo`.
- [`gl/webgl2.goose`](gl/webgl2.goose) and
  [`shim/bridge_webgl2.c`](shim/bridge_webgl2.c):
  buffer copy and readback, indexed UBO/TFB buffer bindings, uniform buffer
  object queries, frag data locations, instanced divisors, integer vertex
  attribute pointers, `draw_range_elements`, occlusion/TFB/timer queries,
  fence sync objects, and transform feedback.
- [`gl/extensions.goose`](gl/extensions.goose) and
  [`shim/bridge_extensions.c`](shim/bridge_extensions.c):
  ANGLE requestable-extension activation, `WEBGL_lose_context`
  (`lose_context`, `restore_context`), `WEBGL_multi_draw`
  (`multi_draw_*_webgl`), and `EXT_disjoint_timer_query_webgl2`
  (`query_counter_ext`, `get_query_parameter_u64`,
  `get_query_counter_bits_ext`).
- [`shim/angle_bridge_internal.h`](shim/angle_bridge_internal.h) and
  [`shim/angle_bridge.c`](shim/angle_bridge.c):
  dynamic loader (`LoadLibraryA` / `dlopen`) for ANGLE offscreen EGL Pbuffer +
  GLES 3.0/2.0 contexts (`eglGetPlatformDisplayEXT`, robust resource
  initialization, WebGL compatibility mode, robust access), MSAA default FBO
  with automatic resolve, CPU unpack transforms, EBO shadow buffer scanning,
  and deterministic software fallback tables.

## Test Suites

1. `tests/webgl_test.goose` — context lifecycle, limits, buffers, shaders, draw validation.
2. `tests/webgl1_pipeline_test.goose` — WebGL 1.0 pipeline state, uniforms, introspection, queries.
3. `tests/webgl2_textures_fbo_test.goose` — 2D/3D/array textures, samplers, FBO/RBO, blit, readback.
4. `tests/webgl2_features_test.goose` — WebGL 2.0 UBOs, instancing, queries, sync, transform feedback.
5. `tests/webgl_angle_live_test.goose` — live ANGLE GPU end-to-end rendering and WebGL 2.0 checks.
6. `tests/webgl_extensions_hardening_test.goose` — `WebGlContextAttributes`, MSAA default FBO,
   `webgl_end_frame`, CPU unpack transforms, feedback-loop/EBO sandbox checks, and extensions
   on both `SoftwareNull` and live ANGLE GPU.
7. `tests/webgl_conformance_stand_test.goose` — native Goose LIT WebGL 1.0/2.0 conformance
   stand modeled on Khronos CTS & dEQP edge cases on `SoftwareNull` and live ANGLE GPU.

## Conformance & Diagnostic Stands

- **Capability Report (`webglreport`-style)**: [`tools/cts/webgl_report.goose`](tools/cts/webgl_report.goose)
  initializes `AutoAngle` (default `vendor/angle`) and prints backend, GL/unmasked driver strings,
  context attributes, WebGL 1.0/2.0 limits, shader precision formats, and supported extensions:
  ```bash
  just report
  ```
- **Khronos WebGL 1.0 & 2.0 CTS Runner**: [`tools/cts/run_khronos_cts.mjs`](tools/cts/run_khronos_cts.mjs),
  [`tools/cts/webgl_cts_host.goose`](tools/cts/webgl_cts_host.goose), and
  [`tools/cts/cts_suite_list.json`](tools/cts/cts_suite_list.json) sparse-checkout the official
  Khronos WebGL CTS into gitignored `vendor/webgl-cts/`, build the persistent Goose command host
  (`bin/webgl_cts_host`), and execute unmodified Khronos `.html` conformance tests directly
  against `goose-webgl` + live ANGLE (supports Node.js or Bun):
  ```bash
  just cts                # run curated WebGL 1.0 & 2.0 CTS manifest (100 tests)
  just cts-webgl1         # run WebGL 1.0 CTS subset
  just cts-webgl2         # run WebGL 2.0 CTS subset
  just cts samplers       # filter by substring (also searches full vendor/webgl-cts tree)
  ```

## Verification

```bash
goose format --check .
goose check webgl.goose
just shims
goose-lit sloc . --smells --include-tests
goose-lit crap . --threshold 25.0
goose-lit tests
```

## License

`goose-webgl` uses the Apache License, Version 2.0. See [LICENSE](LICENSE) for
details.

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
