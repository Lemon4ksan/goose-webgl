# Changelog

## 0.1.0 (2026-12-02)

### Features

* **runtime:** implement WebGL 1.0 and WebGL 2.0 context lifecycle, sticky error reporting, generational handle tables (`(gen << 16) | (slot + 1)`), and fail-closed `WebGlLimits` ceilings (`gl/constants.goose`, `gl/state.goose`, `gl/context.goose`).
* **pipeline:** implement blending, depth/stencil, rasterization, pixel store parameters (`UNPACK_FLIP_Y_WEBGL`, `UNPACK_PREMULTIPLY_ALPHA_WEBGL`), shader and program reflection, WebGL 1.0/2.0 uniforms, generic vertex attributes, `is_*` predicates, and extension-gated state queries (`gl/pipeline_queries.goose`, `shim/bridge_pipeline_queries.c`).
* **textures,fbo:** implement 2D, 3D, 2D array, compressed, copy, immutable storage, and PBO-offset textures, samplers, multisample renderbuffers, internalformat queries, MRT `draw_buffers` and `read_buffer`, `blit_framebuffer`, `clear_buffer*`, `invalidate_*framebuffer`, and `read_pixels` / `read_pixels_pbo` (`gl/textures_fbo.goose`, `shim/bridge_textures_fbo.c`).
* **webgl2:** implement buffer copy and readback, indexed UBO/TFB bindings, uniform block introspection, frag data locations, instanced divisors, integer vertex attributes, `draw_range_elements`, occlusion/TFB/timer queries, fence sync objects, and transform feedback (`gl/webgl2.goose`, `shim/bridge_webgl2.c`).
* **extensions:** implement ANGLE requestable-extension activation, `WEBGL_lose_context`, `WEBGL_multi_draw`, `EXT_disjoint_timer_query_webgl2`, `EXT_texture_filter_anisotropic`, `WEBGL_debug_renderer_info`, `KHR_parallel_shader_compile`, `OES_vertex_array_object`, and float color buffer extensions (`gl/extensions.goose`, `shim/bridge_extensions.c`).
* **bridge:** add C11 dynamic ANGLE loader (`LoadLibraryA` / `dlopen`) with zero link-time SDK headers, `eglGetPlatformDisplayEXT`, ANGLE WebGL-compatibility mode, robust resource initialization, MSAA default FBO with automatic resolve, CPU pixel unpack transforms, EBO shadow buffer scanning, and `SoftwareNull` deterministic fallback (`shim/angle_bridge.c`, `shim/angle_bridge_internal.h`).
* **conformance:** add 7 native `goose-lit` suites, a `webglreport`-style capability reporter (`tools/cts/webgl_report.goose`), and a Khronos WebGL 1.0/2.0 CTS runner (`tools/cts/run_khronos_cts.mjs`, `tools/cts/webgl_cts_host.goose`) passing 100/100 manifest files (22,897/22,897 sub-checks on ANGLE D3D11).
