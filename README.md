# goose-webgl

Sandboxed WebGL 1.0 and WebGL 2.0 runtime (`namespace webgl;`) for Goose.
Uses a strict C11 runtime bridge to dynamically load ANGLE (`libEGL` +
`libGLESv2`) with zero link-time SDK or header dependencies, and automatically
falls back to a deterministic in-memory software backend when ANGLE shared
libraries are not installed.

## Architecture

- [`webgl.goose`](webgl.goose) and [`webgl.build`](webgl.build):
  package entry point and build sidecar compiling `shim/angle_bridge.c`.
- [`gl/constants.goose`](gl/constants.goose): Khronos WebGL 1.0 / 2.0
  numeric `const` table (~290 standard GL constants).
- [`gl/state.goose`](gl/state.goose): `WebGlLimits` fail-closed
  ceilings, `WebGlError`, `WebGlBackend`, `WebGlActiveBackend`, generational
  handle encoding, SoA resource slot tables, and `root struct WebGlContext`.
- [`gl/context.goose`](gl/context.goose): context lifecycle
  (`webgl_create_context`, `webgl_resize`, `webgl_make_current`,
  `webgl_destroy_context`), buffers, shaders, programs, uniforms, textures,
  samplers, VAOs, FBOs, RBOs, pipeline state, draw commands, sticky `get_error`,
  and `webgl_read_pixels_rgba` for RGBA texture compositing in `goose-raven` /
  `anser`.
- [`shim/angle_bridge.c`](shim/angle_bridge.c): C11 dynamic loader
  (`LoadLibraryA` / `dlopen`) for ANGLE offscreen EGL Pbuffer + GLES 3.0/2.0
  contexts and offscreen FBOs, plus a deterministic software/null fallback.

## Verification

```bash
goose format --check .
goose check webgl.goose
gcc -std=c11 -Wall -Wextra -Werror -c shim/angle_bridge.c -o /tmp/angle_bridge.o
goose-lit sloc . --smells
goose-lit tests/webgl_test.goose
```

## License

`goose-webgl` uses the Apache License, Version 2.0. See [LICENSE](LICENSE) for
details.

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
