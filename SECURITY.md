# Security policy

## Supported versions

`goose-webgl` is in pre-1.0 development (`0.x`). Security fixes are applied to
the `main` branch and the latest tagged release recorded in `version.txt`.

## Reporting a vulnerability

Do not open public GitHub issues or pull requests for suspected vulnerabilities.
Report security bugs through [GitHub Private Vulnerability
Reporting](https://github.com/Lemon4ksan/goose-webgl/security/advisories/new).

Include the following details in your report:

- Affected subsystem and source file path (for example, `gl/context.goose` or
  `shim/bridge_textures_fbo.c`).
- A minimal Goose reproducer or sequence of WebGL API calls and shader source
  that triggers the defect.
- The impact class: out-of-bounds read or write in C11 bridge shims, integer
  overflow in VRAM or pixel-unpack size accounting, handle use-after-free or
  cross-context object confusion, uninitialized GPU memory disclosure, or
  draw-call VBO/EBO out-of-bounds access.

Reports receive an initial triage response within 7 days. Once a fix is verified
on `main`, an advisory is published with the release.

## Security boundary and scope

`goose-webgl` treats WebGL API calls, vertex/index buffers, texture uploads,
framebuffer configurations, and GLSL shader source from callers as untrusted
input inside the sandbox boundary:

- Generational handle isolation and object lifetime tracking in `gl/state.goose`
  and `gl/context.goose` (rejecting stale, deleted, or cross-context handles
  before native dispatch).
- Fail-closed resource and memory accounting via `WebGlLimits` (`max_buffers`,
  `max_textures`, `max_shaders`, `max_programs`, `max_vaos`, `max_fbos`,
  `max_rbos`, `max_samplers`, `max_queries`, `max_syncs`, `max_tfbs`,
  `max_vram_bytes`, `max_shader_source_bytes`, `max_draw_count`,
  `max_viewport_width`, `max_viewport_height`).
- Draw-call bounds validation: EBO shadow buffer max-index scanning against
  bound VBO extents, active attribute checks, and framebuffer/texture feedback
  loop rejection.
- ANGLE EGL context hardening in `shim/angle_bridge.c`:
  `EGL_CONTEXT_WEBGL_COMPATIBILITY_ANGLE`,
  `EGL_ROBUST_RESOURCE_INITIALIZATION_ANGLE`, and
  `EGL_CONTEXT_OPENGL_ROBUST_ACCESS_EXT` requested on context creation.
- C11 FFI slice validation, CPU unpack transform bounds (`UNPACK_FLIP_Y_WEBGL`,
  `UNPACK_PREMULTIPLY_ALPHA_WEBGL`, row/image stride), and dynamic library
  loading in `shim/*.c`.

## Out of scope

- Vulnerabilities inside third-party GPU drivers or upstream ANGLE binaries not
  caused by `goose-webgl` validation or bridge code.
- Denial of service requiring local administrator privileges or replacement of
  shared libraries in `lib_dir`.
- Rejecting valid-but-large allocations that exceed configured `WebGlLimits`
  ceilings when the runtime returns `WebGlError.LimitExceeded` or records
  `GL_OUT_OF_MEMORY` without memory corruption.
- Browser-level policies outside the graphics runtime (origin tainting for
  cross-origin images, DOM canvas compositing, or JavaScript JIT sandboxing).
