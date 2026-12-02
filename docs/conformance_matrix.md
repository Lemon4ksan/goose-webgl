# Conformance matrix

`goose-webgl` is verified at two levels: unmodified upstream Khronos WebGL 1.0
and WebGL 2.0 Conformance Test Suite (CTS) HTML tests executed through a
persistent Goose command host, and seven native `goose-lit` test suites covering
both `SoftwareNull` and live ANGLE GPU execution.

## Khronos WebGL 1.0 and 2.0 CTS results

The curated manifest in
[`tools/cts/cts_suite_list.json`](../tools/cts/cts_suite_list.json) selects 100
official tests from `https://github.com/KhronosGroup/WebGL.git` (55 WebGL 1.0
tests under `conformance/*` and 45 WebGL 2.0 tests under `conformance2/*`).
[`tools/cts/run_khronos_cts.mjs`](../tools/cts/run_khronos_cts.mjs) runs each
unmodified `.html` test in an isolated Node.js `vm` context backed by
[`tools/cts/webgl_cts_host.goose`](../tools/cts/webgl_cts_host.goose).

Measured on Windows 11 `x86_64`, Goose `v2026.4`, ANGLE D3D11 (`vendor/angle`),
NVIDIA GeForce RTX 3060:

| CTS category | Manifest files | Passed | Coverage summary |
| :--- | :---: | :---: | :--- |
| WebGL 1.0 state and limits (`conformance/state/*`, `limits/*`, `misc/*`, `context/*`) | 14 | 14 / 14 | Initial state, `getError`, `getString`, `getParameter`, object getters, `is*`, null-object behavior, `hint`, context creation, minimum attribute/texture/uniform limits. |
| WebGL 1.0 buffers and attribs (`conformance/buffers/*`, `attribs/*`) | 8 | 8 / 8 | Target binding rules, `bufferData`/`bufferSubData`, uninitialized zero-fill, index validation, vertex attrib enable/disable and `bindAttribLocation`. |
| WebGL 1.0 shaders, programs, and uniforms (`conformance/programs/*`, `uniforms/*`) | 11 | 11 / 11 | Shader compilation/source, active attribute/uniform reflection, info logs, program lifecycle, uniform arrays, booleans, matrices, unknown/error locations. |
| WebGL 1.0 textures (`conformance/textures/misc/*`) | 8 | 8 / 8 | `getTexParameter`, texture clearing, formats, default texture, `texSubImage2D`, mipmaps, NPOT rules, `copyTexImage2D`/`copyTexSubImage2D`. |
| WebGL 1.0 FBO, rendering, and readback (`conformance/renderbuffers/*`, `rendering/*`, `reading/*`) | 9 | 9 / 9 | Framebuffer completeness, feedback loops, renderbuffer zero-init, blending, culling, out-of-bounds `drawArrays`/`drawElements`, pack alignment, FBO readback invariance. |
| WebGL 1.0 extensions (`conformance/extensions/*`) | 5 | 5 / 5 | `getExtension`, `WEBGL_debug_renderer_info`, `EXT_texture_filter_anisotropic`, `OES_vertex_array_object`, `WEBGL_multi_draw`. |
| WebGL 2.0 state, buffers, and attribs (`conformance2/state/*`, `buffers/*`, `attribs/*`) | 10 | 10 / 10 | GLES 3.0 strings and getters, `copyBufferSubData` contents/restrictions, buffer target separation, `getBufferSubData`, `vertexAttribIPointer` and integer rendering. |
| WebGL 2.0 programs, UBOs, and textures (`conformance2/programs/*`, `uniforms/*`, `textures/*`, `samplers/*`) | 11 | 11 / 11 | `getUniformIndices`, `getFragDataLocation`, uniform block drawing/queries, sub-source uniform arrays, `texStorage2D`/`3D`, PBO texture uploads, sampler objects and multi-context isolation. |
| WebGL 2.0 FBO, rendering, and readback (`conformance2/renderbuffers/*`, `rendering/*`, `reading/*`) | 12 | 12 / 12 | Layered FBO attachments, `invalidateFramebuffer`, `readBuffer`, `blitFramebuffer`, `clearBuffer*`, MRT `drawBuffers`, instanced arrays, `gl_VertexID`, FBO/PBO/pack-parameter `readPixels`. |
| WebGL 2.0 sync, query, TFB, VAO, extensions, and misc (`conformance2/sync/*`, `query/*`, `transform_feedback/*`, `vertex_arrays/*`, `extensions/*`, `misc/*`, `context/*`) | 12 | 12 / 12 | Fence sync objects, occlusion and timer queries, transform feedback, VAOs, `EXT_texture_filter_anisotropic`, `EXT_disjoint_timer_query_webgl2`, `EXT_color_buffer_float`, `instanceof`, null-object behavior, context type checks. |
| **Total curated Khronos CTS manifest** | **100** | **100 / 100** | **22,897 / 22,897 individual CTS sub-checks passed (0 failures).** |

## Native `goose-lit` test suites

All seven suites in `tests/` execute via `goose-lit tests` without external
JavaScript or network dependencies. Live GPU cases automatically use
`vendor/angle` when present and call `lit::skip` when ANGLE binaries are absent.

| Suite | Scope | Backends |
| :--- | :--- | :--- |
| [`tests/webgl_test.goose`](../tests/webgl_test.goose) | Context lifecycle, `WebGlLimits` ceilings, generational handle rejection, buffers, shaders, programs, draw bounds, and software RGBA readback. | `SoftwareNull` |
| [`tests/webgl1_pipeline_test.goose`](../tests/webgl1_pipeline_test.goose) | WebGL 1.0/2.0 masks, blending, stencil, rasterization, pixel store, shader/program introspection, uniforms, generic vertex attribs, `is_*`, and `get_*` queries. | `SoftwareNull` |
| [`tests/webgl2_textures_fbo_test.goose`](../tests/webgl2_textures_fbo_test.goose) | 2D/3D/2D array/compressed/immutable/PBO textures, samplers, MSAA RBOs, internalformat queries, MRT, `blit_framebuffer`, `clear_buffer*`, `invalidate_*`, and `read_pixels`. | `SoftwareNull` |
| [`tests/webgl2_features_test.goose`](../tests/webgl2_features_test.goose) | Buffer copy and readback, indexed UBO/TFB bindings, uniform block introspection, instancing divisors, integer attribs, `draw_range_elements`, queries, fence sync, and transform feedback. | `SoftwareNull` |
| [`tests/webgl_angle_live_test.goose`](../tests/webgl_angle_live_test.goose) | End-to-end GPU shader compilation, quad/triangle rasterization, textures and samplers, offscreen FBO/MRT/blit, instancing, UBOs, queries, sync, transform feedback, and resize. | Live ANGLE (skips if absent) |
| [`tests/webgl_extensions_hardening_test.goose`](../tests/webgl_extensions_hardening_test.goose) | `WebGlContextAttributes`, MSAA default FBO resolve, `webgl_end_frame`, CPU unpack transforms, feedback-loop and EBO sandbox checks, `WEBGL_lose_context`, `WEBGL_multi_draw`, and timer queries. | `SoftwareNull` and live ANGLE |
| [`tests/webgl_conformance_stand_test.goose`](../tests/webgl_conformance_stand_test.goose) | Native Khronos CTS and dEQP edge-case stand covering initial state, buffers, GLSL, NPOT/cubemap/strided textures, FBO readback, primitive restart, sync, query, TFB, and multi-context isolation. | `SoftwareNull` and live ANGLE |

## Reproduction commands

Run all native `goose-lit` suites and static checks:

```bash
just check
just shims
just test
goose-lit sloc . --smells --include-tests
goose-lit crap . --threshold 25.0
```

Print the active backend capability and limits report:

```bash
just report
# Or force SoftwareNull explicitly:
goose build --cc gcc -o bin/webgl_report tools/cts/webgl_report.goose
./bin/webgl_report --software
```

Run the upstream Khronos WebGL 1.0 and 2.0 CTS manifest (requires Node.js 20+ or
Bun; sparse-clones `KhronosGroup/WebGL` into `vendor/webgl-cts/` automatically
on first run):

```bash
just cts                # all 100 manifest files (ANGLE via vendor/angle)
just cts-webgl1         # 55 WebGL 1.0 manifest files
just cts-webgl2         # 45 WebGL 2.0 manifest files
just cts samplers       # filter by substring across manifest and full CTS tree
```

Run a headless CI smoke check of the CTS harness without GPU libraries:

```bash
node tools/cts/run_khronos_cts.mjs --software --filter gl-initial-state
```
