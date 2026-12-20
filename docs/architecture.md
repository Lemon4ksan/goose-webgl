# Architecture

`goose-webgl` implements a sandboxed WebGL 1.0 and WebGL 2.0 runtime in two
layers: specification validation and state tracking in Goose (`gl/*.goose`), and
dynamic EGL/GLES dispatch plus software emulation in C11 (`shim/*.c`).

## Generational handle encoding

Callers never receive raw OpenGL integer names. Every WebGL object (buffer,
texture, shader, program, VAO, FBO, RBO, sampler, query, sync, and transform
feedback) is stored in a per-kind slot array on `root struct WebGlContext`
(`gl/state.goose`). Handles pack a 16-bit non-zero generation in the upper half
and a 1-based slot index in the lower half:

```text
31                16 15                 0
+-------------------+-------------------+
| generation (1..N) | slot_index + 1    |
+-------------------+-------------------+
```

`WEBGL_HANDLE_NONE` is `0`, and `WEBGL_FOREIGN_HANDLE` (`0xDEAD0002`) marks
cross-context objects in test harnesses. Deleting a resource marks its slot dead
(or `delete_pending` while still referenced by an active VAO, FBO, program, or
transform feedback) and increments `generation` (wrapping past `0` to `1`).
Lookup helpers (`lookup_buffer`, `lookup_texture`, and counterparts) reject any
handle whose index is out of range, whose slot is not alive, or whose generation
does not match. Invalid handles record `GL_INVALID_OPERATION` and never reach
the C11 bridge.

## Fail-closed limits and VRAM accounting

`WebGlLimits` (`gl/state.goose`) defines per-context resource caps before native
allocation:

| Field | Default | Enforced at |
| :--- | :---: | :--- |
| `max_buffers`, `max_textures` | `1024` | `create_buffer`, `create_texture` |
| `max_shaders`, `max_vaos` | `512` | `create_shader`, `create_vertex_array` |
| `max_programs`, `max_fbos`, `max_rbos`, `max_samplers` | `256` | Respective `create_*` calls |
| `max_queries`, `max_syncs` | `128` | `create_query`, `fence_sync` |
| `max_tfbs` | `64` | `create_transform_feedback` |
| `max_vram_bytes` | `256 MiB` | Context creation, resize, buffer data, texture storage/images, renderbuffer storage |
| `max_shader_source_bytes` | `256 KiB` | `shader_source` |
| `max_draw_count` | `16,777,216` | `draw_arrays*`, `draw_elements*`, `draw_range_elements`, `multi_draw_*` |
| `max_viewport_width`, `max_viewport_height` | `4096` | `webgl_create_context`, `webgl_resize`, texture and renderbuffer dimensions |

VRAM accounting uses overflow-safe replacement checks (`vram_can_replace` and
`vram_apply_replace`). Re-allocating an existing buffer, texture mip level,
cubemap face, renderbuffer, or drawing buffer subtracts the previous byte count
before checking whether the new byte count fits within `max_vram_bytes`. Failed
checks record `GL_OUT_OF_MEMORY` (or return `WebGlError.LimitExceeded` on
context creation) without mutating native state.

## C11 dynamic ANGLE loader

All five bridge files (`shim/angle_bridge.c`, `shim/bridge_pipeline_queries.c`,
`shim/bridge_textures_fbo.c`, `shim/bridge_webgl2.c`, and
`shim/bridge_extensions.c`) share `shim/angle_bridge_internal.h` and compile
with `-std=c11 -O2 -Wall -Wextra -Werror` without EGL or OpenGL ES SDK headers.
Required EGL 1.4/1.5 and GLES 2.0/3.0 enums, typedefs, and function pointer
tables are pinned in `shim/angle_bridge_internal.h`.

At context creation, the loader searches `lib_dir` (if provided), executable-
relative directories, and system library paths for `libEGL` and `libGLESv2`
using `LoadLibraryA` on Windows and `dlopen` on Linux and macOS. When present,
it resolves `eglGetPlatformDisplayEXT` and maps `WebGlAnglePlatform` to ANGLE's
platform enum (`D3D11`, `Vulkan`, `Metal`, `OpenGL`, `SwiftShader`, or `Auto`).
It tries an OpenGL ES 3.0 context first (`AngleGles3`) and falls back to OpenGL
ES 2.0 (`AngleGles2`) when ES 3.0 is unavailable.

## ANGLE WebGL-compatibility hardening

When creating an ANGLE EGL context, `shim/angle_bridge.c` queries display and
client extensions and requests three ANGLE hardening attributes whenever
supported:

- `EGL_CONTEXT_WEBGL_COMPATIBILITY_ANGLE` (`0x33AC`): enforces WebGL 1.0/2.0
  driver validation rules in ANGLE (including GLSL validator restrictions and
  explicit extension activation via `glRequestExtensionANGLE`).
- `EGL_ROBUST_RESOURCE_INITIALIZATION_ANGLE` (`0x3453`): zero-initializes
  uninitialized textures, buffers, and renderbuffers on the GPU to prevent
  cross-process video memory disclosure.
- `EGL_CONTEXT_OPENGL_ROBUST_ACCESS_EXT` (`0x30BF`): enables driver-level
  out-of-bounds buffer access protection.

In addition, `gl/context.goose` and `shim/angle_bridge.c` enforce draw-call
safety in the runtime itself:

- Element array buffers maintain a shadow byte copy in the C bridge so
  `webgl_bridge_ebo_max_index` computes the maximum referenced vertex index
  (handling `GL_PRIMITIVE_RESTART_FIXED_INDEX`) before dispatching
  `draw_elements*`, rejecting out-of-bounds VBO accesses with
  `GL_INVALID_OPERATION`.
- Active sampler texture units are checked against the bound draw framebuffer
  attachments before drawing to reject texture/FBO feedback loops.
- `UNPACK_FLIP_Y_WEBGL` and `UNPACK_PREMULTIPLY_ALPHA_WEBGL` transforms are
  applied on bounded CPU copies inside the bridge prior to GLES texture upload.

## MSAA default framebuffer and resolve

Offscreen rendering targets an EGL Pbuffer surface backed by an internal
default framebuffer object. When `WebGlContextAttributes.antialias` is `true`,
the C bridge creates a multisample color renderbuffer (plus depth/stencil
renderbuffers matching `attrs.depth` and `attrs.stencil`) paired with a
single-sample resolve framebuffer. `webgl_read_pixels_rgba`, `read_pixels`,
`copy_tex_image_2d`, and `copy_tex_sub_image_2d` automatically blit-resolve the
MSAA default FBO before reading. Calling `webgl_end_frame` clears the default
drawing buffer when `attrs.preserve_drawing_buffer` is `false`.

## SoftwareNull fallback

When `WebGlBackend.SoftwareNull` is requested, or when `WebGlBackend.AutoAngle`
cannot load ANGLE shared libraries, `shim/angle_bridge.c` initializes an
in-memory `SoftwareNull` context (`WebGlActiveBackend.SoftwareNull`). It stores
an RGBA8 software framebuffer, buffer byte storage, texture metadata, shader and
program compilation/reflection tables, sampler/FBO/RBO/VAO/query/sync/TFB state,
and full WebGL 1.0/2.0 error validation. Because `SoftwareNull` has no GPU or
window-system dependency, it runs deterministically in headless Linux, macOS,
and Windows CI environments.

## Runtime vs. browser boundary

`goose-webgl` owns the WebGL 1.0/2.0 state machine, handle isolation, resource
limits, ANGLE driver bridge, and RGBA8 offscreen readback. Responsibilities that
belong to an embedding browser or application remain outside this package:

- Cross-origin image tainting (`CORS` / `origin-clean` checks) for DOM media
  elements.
- Window presentation, swapchain compositing, and input event dispatch (callers
  composite `webgl_read_pixels_rgba` output into their own UI or compositor).
- JavaScript or WebAssembly TypedArray bindings and event-loop scheduling
  (embedders call `webgl_tick_event_loop` between task turns when
  `defer_async_queries` is enabled).

## Why no parallel slice was added

`goose-webgl` already keeps zero mutable globals in Goose, stores all 11
resource tables inside caller-owned `root struct WebGlContext`, validates errors
before crossing into C11, and ships the live Khronos WebGL 1.0/2.0 CTS oracle
(`tools/cts/run_khronos_cts.mjs`). A second parallel slice would duplicate that
structure.

## Known structural notes

- **Cross-context SoftwareNull UBO table**: `g_sw_ubo_bindings` and
  `g_sw_ubo_next_evict` in `shim/bridge_webgl2.c` are process-global rather than
  per-`BridgeCtx`. Under slot pressure, one SoftwareNull context can evict
  another context's UBO bindings.
- **Unprotected C context table**: `g_ctxs` and `g_ctx_gen` in
  `shim/angle_bridge.c` carry no mutex while `g_current_angle_handle` is
  thread-local; callers must synchronize context creation and teardown.
- **Skips and headless CI**: native ANGLE tests call `lit::skip(...)` when
  `vendor/angle` DLLs are absent. In `tools/cts/run_khronos_cts.mjs`, skipped
  sub-checks are summarized explicitly and `--fail-on-skip` opts into a non-zero
  exit code.

## Source logbook

Generated invariant, defense, and quirk annotations live in
[internals.md](internals.md) and are validated via `python tools/logbook.py --check`.
