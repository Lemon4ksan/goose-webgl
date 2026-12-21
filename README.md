# goose-webgl

<p>
  <a href="https://github.com/Lemon4ksan/goose-webgl/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Lemon4ksan/goose-webgl/ci.yml?branch=main&style=flat-square" alt="CI"></a>
  <a href="https://github.com/Lemon4ksan/goose-webgl/releases"><img src="https://img.shields.io/github/v/release/Lemon4ksan/goose-webgl?style=flat-square" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-lightgrey.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/aardappel/goose"><img src="https://img.shields.io/badge/goose-v2026.5+-1f2328.svg?style=flat-square" alt="Goose"></a>
</p>

Sandboxed WebGL 1.0 and WebGL 2.0 runtime (`namespace webgl;`) for [Goose](https://github.com/aardappel/goose), dynamically loading ANGLE (`libEGL` / `libGLESv2` over D3D11, Vulkan, Metal, OpenGL, or SwiftShader) with automatic `SoftwareNull` fallback and zero link-time SDK headers. For WebGPU, see [`goose-webgpu`](https://github.com/Lemon4ksan/goose-webgpu).

## Quick start

```goose
import binary;
import std;
import webgl from "github.com/Lemon4ksan/goose-webgl@v0.1.0";

fn main() {
    var ctx = webgl::WebGlContext { .. };
    let err = webgl::webgl_create_context(
        ctx, 64, 64,
        webgl::WebGlBackend.AutoAngle,
        webgl::WebGlLimits { .. },
        "vendor/angle",
    );
    guard err == webgl::WebGlError.Ok else { return; }
    defer webgl::webgl_destroy_context(ctx);

    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, "#version 300 es\nlayout(location=0) in vec2 p;\nvoid main(){gl_Position=vec4(p,0.0,1.0);}\n");
    webgl::shader_source(ctx, fs, "#version 300 es\nprecision highp float;\nout vec4 c;\nvoid main(){c=vec4(0.95,0.35,0.15,1.0);}\n");
    guard webgl::compile_shader(ctx, vs) && webgl::compile_shader(ctx, fs) else { return; }

    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    guard webgl::link_program(ctx, prog) else { return; }
    webgl::use_program(ctx, prog);

    var verts: f32[6] = [0.0, 0.75, -0.75, -0.75, 0.75, -0.75];
    var vbytes: u8[>..] = [];
    for v in verts { binary::write_f32le(vbytes, v); }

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
    if webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, pixels[..]) {
        print("backend=", webgl::webgl_active_backend_name(ctx.active_backend));
    }
}
```

See [`examples/triangle.goose`](examples/triangle.goose) for the full runnable example.

## Architecture and subsystems

All WebGL objects use 32-bit generational handles `(generation << 16) | (slot + 1)` inside `root struct WebGlContext`, rejecting stale or foreign handles before touching C11 shims. Before GPU dispatch, `WebGlLimits` enforces object count caps, viewport bounds, shader source size, draw counts, and `max_vram_bytes`, plus feedback-loop and EBO shadow index checks.

| Subsystem | Files | Scope |
| :--- | :--- | :--- |
| Constants & state | `gl/constants.goose`, `gl/state.goose` | WebGL 1/2/extension constants, `WebGlLimits`, generational slot tables. |
| Context & draw | `gl/context.goose` | Lifecycle, buffers, shaders, programs, VAOs, FBOs, RBOs, `get_error`, RGBA readback. |
| Pipeline & queries | `gl/pipeline_queries.goose`, `shim/bridge_pipeline_queries.c` | Blend/depth/stencil, pixel store, reflection, uniforms, `is_*`/`get_*`. |
| Textures & FBOs | `gl/textures_fbo.goose`, `shim/bridge_textures_fbo.c` | 2D/3D/array/compressed textures, samplers, MSAA, MRT, blit, PBO readback. |
| WebGL 2.0 | `gl/webgl2.goose`, `shim/bridge_webgl2.c` | UBOs, TFB, instancing, integer attribs, occlusion/timer queries, fence syncs. |
| Extensions | `gl/extensions.goose`, `shim/bridge_extensions.c` | `WEBGL_lose_context`, `WEBGL_multi_draw`, timer query, debug info, parallel compile, float FBOs. |
| ANGLE bridge | `shim/angle_bridge.c` | Runtime `LoadLibraryA`/`dlopen` loader, EGL setup, MSAA resolve, `SoftwareNull`. |

## Build and test

```bash
just check
just test
just fmt-check
just license-check
```

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
