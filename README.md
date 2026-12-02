# goose-webgl

[![Goose
Language](https://img.shields.io/badge/lang-goose-blue.svg?style=flat-square)](https://github.com/aardappel/goose)
[![License](https://img.shields.io/badge/license-Apache%202.0-lightgrey.svg?style=flat-square)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/Lemon4ksan/goose-webgl/ci.yml?branch=main&style=flat-square)](https://github.com/Lemon4ksan/goose-webgl/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Lemon4ksan/goose-webgl?style=flat-square)](https://github.com/Lemon4ksan/goose-webgl/releases)
[![Platform: Linux
x64](https://img.shields.io/badge/platform-Linux%20x64-blue.svg?style=flat-square)](https://github.com/Lemon4ksan/goose-webgl/releases)
[![Platform: macOS
arm64](https://img.shields.io/badge/platform-macOS%20arm64-blue.svg?style=flat-square)](https://github.com/Lemon4ksan/goose-webgl/releases)
[![Platform: Windows
x64](https://img.shields.io/badge/platform-Windows%20x64-blue.svg?style=flat-square)](https://github.com/Lemon4ksan/goose-webgl/releases)

Sandboxed WebGL 1.0 and WebGL 2.0 runtime (`namespace webgl;`) for the
[Goose programming language](https://github.com/aardappel/goose).

## Architecture

`goose-webgl` separates WebGL specification validation and resource accounting
in Goose (`gl/*.goose`) from dynamic native driver dispatch in C11 (`shim/*.c`).
All caller-facing WebGL objects (buffers, textures, shaders, programs, VAOs,
FBOs, RBOs, samplers, queries, syncs, and transform feedbacks) are addressed
through 32-bit generational handles encoded as `(generation << 16) | (slot + 1)`
inside `root struct WebGlContext`. Deleting a resource increments its slot
generation, so stale, deleted, or foreign handles are rejected with
`GL_INVALID_OPERATION` before reaching the C bridge.

Before allocating GPU storage or dispatching draw calls, the Goose runtime
enforces fail-closed ceilings configured in `WebGlLimits` (object count caps,
viewport bounds, `max_shader_source_bytes`, `max_draw_count`, and
`max_vram_bytes`), checks draw calls for framebuffer/texture feedback loops, and
validates indexed draws against bound VBO sizes using an EBO shadow buffer.

The C11 bridge (`shim/angle_bridge.c` and four domain translation units) loads
ANGLE (`libEGL` and `libGLESv2`) dynamically via `LoadLibraryA` or `dlopen` with
zero link-time EGL or GLES SDK headers. When ANGLE is present, context creation
selects the requested platform via `eglGetPlatformDisplayEXT` (D3D11, Vulkan,
Metal, OpenGL, or SwiftShader) and enables ANGLE WebGL-compatibility mode,
robust resource initialization, and robust buffer access. When `antialias` is
enabled, the bridge allocates an MSAA default framebuffer and resolves it on
readback. When ANGLE shared libraries are unavailable, `AutoAngle` falls back
automatically to the deterministic in-memory `SoftwareNull` backend.

## Subsystems

| Subsystem | Implementation scope |
| :--- | :--- |
| Constants and state | [`gl/constants.goose`](gl/constants.goose) and [`gl/state.goose`](gl/state.goose): WebGL 1.0, WebGL 2.0, and extension numeric constants; `WebGlLimits`, `WebGlContextAttributes`, `WebGlAnglePlatform`, `WebGlError`, generational handle encoding, resource slot tables, and `root struct WebGlContext`. |
| Context lifecycle and core draw | [`gl/context.goose`](gl/context.goose): `webgl_create_context`, `webgl_resize`, `webgl_make_current`, `webgl_end_frame`, `webgl_destroy_context`, buffers, shaders, programs, textures, samplers, VAOs, FBOs, RBOs, feedback-loop and EBO bounds validation, sticky `get_error`, and `webgl_read_pixels_rgba`. |
| Pipeline state and queries | [`gl/pipeline_queries.goose`](gl/pipeline_queries.goose) and [`shim/bridge_pipeline_queries.c`](shim/bridge_pipeline_queries.c): color/depth/stencil masks, blending, stencil ops, rasterization, pixel store parameters (`UNPACK_FLIP_Y_WEBGL`, `UNPACK_PREMULTIPLY_ALPHA_WEBGL`), shader/program reflection, uniforms, generic vertex attributes, `is_*` predicates, and extension-gated `get_*` queries. |
| Textures, samplers, and FBOs | [`gl/textures_fbo.goose`](gl/textures_fbo.goose) and [`shim/bridge_textures_fbo.c`](shim/bridge_textures_fbo.c): 2D, 3D, 2D array, compressed, copy, immutable storage, and PBO-offset textures, CPU unpack transforms, samplers (`EXT_texture_filter_anisotropic`), MSAA renderbuffers, internalformat queries, MRT `draw_buffers` / `read_buffer`, `blit_framebuffer`, `clear_buffer*`, `invalidate_*framebuffer`, and `read_pixels` / `read_pixels_pbo`. |
| WebGL 2.0 features | [`gl/webgl2.goose`](gl/webgl2.goose) and [`shim/bridge_webgl2.c`](shim/bridge_webgl2.c): buffer copy and readback, indexed UBO and TFB bindings, uniform block queries, frag data locations, instanced divisors, integer vertex attribute pointers, `draw_range_elements`, occlusion/TFB/timer queries, fence syncs, and transform feedback. |
| Extensions | [`gl/extensions.goose`](gl/extensions.goose) and [`shim/bridge_extensions.c`](shim/bridge_extensions.c): ANGLE requestable-extension probing and activation, `WEBGL_lose_context`, `WEBGL_multi_draw`, `EXT_disjoint_timer_query_webgl2`, `WEBGL_debug_renderer_info`, `KHR_parallel_shader_compile`, `OES_vertex_array_object`, and float color buffer extensions. |
| Dynamic ANGLE and software bridge | [`shim/angle_bridge.c`](shim/angle_bridge.c) and [`shim/angle_bridge_internal.h`](shim/angle_bridge_internal.h): runtime `LoadLibraryA` / `dlopen` loader, offscreen EGL Pbuffer and GLES 3.0/2.0 setup, MSAA default FBO with resolve, EBO shadow scanning, and deterministic `SoftwareNull` tables. |

## Quick start

Import `webgl` from the repository tag:

```goose
import webgl from "github.com/Lemon4ksan/goose-webgl@v0.1.0";
```

Tested with Goose `v2026.4` on Linux `x86_64`, macOS `arm64`, and Windows
`x86_64`. Prerequisites and constraints:

- Building `webgl` compiles five C11 shims (`shim/*.c`) and requires GCC or
  Clang. No link-time ANGLE, EGL, or OpenGL ES headers or import libraries are
  required.
- GPU rendering loads `libEGL` and `libGLESv2` dynamically from `lib_dir` (for
  example, `vendor/angle`) or the system library search path. When absent,
  `WebGlBackend.AutoAngle` falls back to `WebGlActiveBackend.SoftwareNull`.
- `v0.x` is pre-1.0. Public APIs may change before `1.0.0`.

### 1. Offscreen WebGL 2.0 triangle and RGBA readback

See the runnable standalone version in
[`examples/triangle.goose`](examples/triangle.goose):

```goose
import binary;
import std;
import webgl from "github.com/Lemon4ksan/goose-webgl@v0.1.0";

fn main() {
    var ctx = webgl::WebGlContext { .. };
    let err = webgl::webgl_create_context(
        ctx,
        64,
        64,
        webgl::WebGlBackend.AutoAngle,
        webgl::WebGlLimits { .. },
        "vendor/angle",
    );
    guard err == webgl::WebGlError.Ok else { return; }
    defer webgl::webgl_destroy_context(ctx);

    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(
        ctx,
        vs,
        "#version 300 es\nlayout(location = 0) in vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n",
    );
    webgl::shader_source(
        ctx,
        fs,
        "#version 300 es\nprecision highp float;\nout vec4 out_color;\nvoid main() { out_color = vec4(0.95, 0.35, 0.15, 1.0); }\n",
    );
    guard webgl::compile_shader(ctx, vs) && webgl::compile_shader(ctx, fs) else { return; }

    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    guard webgl::link_program(ctx, prog) else { return; }
    webgl::use_program(ctx, prog);

    var verts: f32[6] = [0.0, 0.75, -0.75, -0.75, 0.75, -0.75];
    var vbytes: u8[>..] = [];
    for v in verts {
        binary::write_f32le(vbytes, v);
    }

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    webgl::clear_color(ctx, 0.08, 0.12, 0.20, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);

    var pixels: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    let ok = webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, pixels[..]);
    if ok {
        print("backend=", webgl::webgl_active_backend_name(ctx.active_backend));
    }
}
```

### 2. Custom limits, MSAA context attributes, and platform selection

```goose
import webgl from "github.com/Lemon4ksan/goose-webgl@v0.1.0";

fn main() {
    var ctx = webgl::WebGlContext { .. };
    let limits = webgl::WebGlLimits {
        max_vram_bytes: 64 * 1024 * 1024,
        max_viewport_width: 2048,
        max_viewport_height: 2048,
        ..
    };
    let attrs = webgl::WebGlContextAttributes {
        alpha: true,
        depth: true,
        stencil: false,
        antialias: true,
        preserve_drawing_buffer: false,
        ..
    };

    let err = webgl::webgl_create_context(
        ctx,
        512,
        512,
        webgl::WebGlBackend.AutoAngle,
        limits,
        "vendor/angle",
        attrs,
        webgl::WebGlAnglePlatform.D3D11,
        2,
    );
    guard err == webgl::WebGlError.Ok else { return; }
    defer webgl::webgl_destroy_context(ctx);

    webgl::clear_color(ctx, 0.0, 0.5, 1.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::webgl_end_frame(ctx);
}
```

### 3. Enabling extensions and simulating context loss

```goose
import webgl from "github.com/Lemon4ksan/goose-webgl@v0.1.0";

fn main() {
    var ctx = webgl::WebGlContext { .. };
    let err = webgl::webgl_create_context(ctx, 64, 64, webgl::WebGlBackend.SoftwareNull);
    guard err == webgl::WebGlError.Ok else { return; }
    defer webgl::webgl_destroy_context(ctx);

    if webgl::get_extension(ctx, "WEBGL_lose_context") {
        webgl::lose_context(ctx);
        let lost_err = webgl::get_error(ctx);
        assert(lost_err == webgl::GL_CONTEXT_LOST_WEBGL);
        let restored = webgl::restore_context(ctx);
        assert(restored);
    }
}
```

## Build and test

With [`just`](https://github.com/casey/just) installed:

```bash
just check          # goose check webgl.goose and goose-lit check .
just test           # run all 7 native goose-lit suites
just shims          # compile all 5 C11 shims with -std=c11 -O2 -Wall -Wextra -Werror
just example        # build and run examples/triangle.goose
just report         # run the webglreport-style capability stand
just cts            # run the curated 100-file Khronos WebGL 1.0 & 2.0 CTS manifest
just license-check  # verify Apache-2.0 SPDX headers across source files
```

Without `just`, invoke the tools directly:

```bash
goose format --check .
goose format --check examples/triangle.goose tools/cts/webgl_report.goose tools/cts/webgl_cts_host.goose
goose check webgl.goose
goose check examples/triangle.goose
goose-lit sloc . --smells --include-tests
goose-lit crap . --threshold 25.0
goose-lit tests
python tools/licensing.py --check
```

Run the Khronos CTS runner against `SoftwareNull` without ANGLE binaries:

```bash
node tools/cts/run_khronos_cts.mjs --software --filter gl-initial-state
```

## Conformance

Verified on Windows 11 `x86_64` with ANGLE D3D11 on an NVIDIA GeForce RTX 3060
against unmodified upstream Khronos WebGL Conformance Test Suite HTML tests
(`tools/cts/cts_suite_list.json`):

| Conformance suite | Manifest files passed | Sub-checks passed | Backend |
| :--- | :---: | :---: | :--- |
| Khronos WebGL 1.0 CTS (`conformance/*`) | 55 / 55 (100%) | Included in total | ANGLE D3D11 (RTX 3060) |
| Khronos WebGL 2.0 CTS (`conformance2/*`) | 45 / 45 (100%) | Included in total | ANGLE D3D11 (RTX 3060) |
| Combined curated Khronos CTS manifest | 100 / 100 (100%) | 22,897 / 22,897 | ANGLE D3D11 (RTX 3060) |
| Native `goose-lit` suites (`tests/*.goose`) | 7 / 7 suites | All assertions | `SoftwareNull` and live ANGLE |

See [docs/conformance_matrix.md](docs/conformance_matrix.md) for the suite
breakdown and reproduction commands.

## Documentation

- [Architecture](docs/architecture.md): generational handles, `WebGlLimits` VRAM
  accounting, dynamic ANGLE loading, MSAA default FBO resolve, `SoftwareNull`
  fallback, and runtime boundaries.
- [Conformance matrix](docs/conformance_matrix.md): Khronos WebGL 1.0/2.0 CTS
  results, native `goose-lit` test coverage, and reproduction commands.
- [Contributing](CONTRIBUTING.md) and [Security policy](SECURITY.md): sandbox
  invariants, C11 shim rules, pull request checklist, and vulnerability
  reporting.

## License

`goose-webgl` uses the Apache License, Version 2.0. See [LICENSE](LICENSE) for
details.

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
