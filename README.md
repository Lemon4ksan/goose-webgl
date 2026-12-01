# goose-webgl

Sandboxed WebGL 1.0 and WebGL 2.0 runtime (`namespace webgl;`) for Goose.
Uses a C11 runtime bridge to dynamically load ANGLE (`libEGL` + `libGLESv2`)
with zero link-time SDK or header dependencies, and falls back to an in-memory
deterministic software backend when ANGLE shared libraries are unavailable.

## Architecture

- [`webgl.goose`](webgl.goose) and [`webgl.build`](webgl.build):
  package entry point and build sidecar compiling all four `shim/*.c` bridge
  translation units.
- [`gl/constants.goose`](gl/constants.goose): Khronos WebGL 1.0 and WebGL 2.0
  numeric `const` definitions (605 standard GL enums and limits).
- [`gl/state.goose`](gl/state.goose): `WebGlLimits` fail-closed ceilings,
  `WebGlContextAttributes`, `WebGlError`, `WebGlBackend`, `WebGlActiveBackend`,
  generational handle encoding, SoA resource slot tables, `root struct
  WebGlContext`, handle lookups, and shared enum/size validators.
- [`gl/context.goose`](gl/context.goose): context lifecycle
  (`webgl_create_context`, `webgl_resize`, `webgl_make_current`,
  `webgl_destroy_context`), core buffers, shaders, programs, textures,
  samplers, VAOs, FBOs, RBOs, draw commands, sticky `get_error`, and
  `webgl_read_pixels_rgba`.
- [`gl/pipeline_queries.goose`](gl/pipeline_queries.goose) and
  [`shim/bridge_pipeline_queries.c`](shim/bridge_pipeline_queries.c):
  color/depth/stencil masks, blending, stencil operations, rasterization state,
  pixel store parameters, shader/program operations and reflection, WebGL 1.0
  and 2.0 uniforms, generic vertex attributes, `is_*` predicates, `get_*` state
  and object queries, context attributes/loss, and extension queries.
- [`gl/textures_fbo.goose`](gl/textures_fbo.goose) and
  [`shim/bridge_textures_fbo.c`](shim/bridge_textures_fbo.c):
  2D/3D/array/compressed/copy/immutable texture storage, PBO-offset texture
  uploads, sampler parameters and getters, multisample renderbuffers,
  internalformat queries, MRT `draw_buffers`/`read_buffer`, `blit_framebuffer`,
  `clear_buffer*`, `invalidate_*framebuffer`, and general `read_pixels` /
  `read_pixels_pbo`.
- [`gl/webgl2.goose`](gl/webgl2.goose) and
  [`shim/bridge_webgl2.c`](shim/bridge_webgl2.c):
  buffer copy and readback, indexed UBO/TFB buffer bindings, uniform buffer
  object queries, frag data locations, instanced divisors, integer vertex
  attribute pointers, `draw_range_elements`, occlusion/TFB queries, fence sync
  objects, and transform feedback.
- [`shim/angle_bridge_internal.h`](shim/angle_bridge_internal.h) and
  [`shim/angle_bridge.c`](shim/angle_bridge.c):
  dynamic loader (`LoadLibraryA` / `dlopen`) for ANGLE offscreen EGL Pbuffer +
  GLES 3.0/2.0 contexts, all 234 GLES 2.0/3.0 function pointers, offscreen FBO
  management, and deterministic software fallback tables.

## Verification

```bash
goose format --check .
goose check webgl.goose
just shims
goose-lit sloc . --smells
goose-lit tests
```

## License

`goose-webgl` uses the Apache License, Version 2.0. See [LICENSE](LICENSE) for
details.

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
