// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 resource limits, context attributes, error/backend enums,
// SoA handle slots, tracked context state (`root struct WebGlContext`),
// generational handle lookups, and shared validation helpers.
namespace webgl;

import .constants;

const WEBGL_HANDLE_NONE:          u32 = 0;
const WEBGL_FOREIGN_HANDLE:       u32 = 0xDEAD0002;
const WEBGL_MAX_TEX_UNITS:        u32 = 32;
const WEBGL_MAX_VERTEX_ATTRIBS:   u32 = 16;
const WEBGL_MAX_DRAW_BUFFERS:     u32 = 16;
const WEBGL_MAX_INDEXED_BINDINGS: u32 = 32;
const WEBGL_MAX_MIP_LEVELS:       u32 = 16;
const WEBGL_SLOT_INDEX_MASK:      u32 = 0x0000FFFF;
const WEBGL_MAX_SLOTS_PER_KIND:   u32 = 65534;

// Fail-closed resource ceilings enforced before calling the native bridge.
struct WebGlLimits {
    max_buffers:             u32 = 1024,
    max_textures:            u32 = 1024,
    max_shaders:             u32 = 512,
    max_programs:            u32 = 256,
    max_vaos:                u32 = 512,
    max_fbos:                u32 = 256,
    max_rbos:                u32 = 256,
    max_samplers:            u32 = 256,
    max_queries:             u32 = 128,
    max_syncs:               u32 = 128,
    max_tfbs:                u32 = 64,
    max_vram_bytes:          u64 = 256 * 1024 * 1024,
    max_shader_source_bytes: u32 = 256 * 1024,
    max_draw_count:          u32 = 16 * 1024 * 1024,
    max_viewport_width:      u32 = 4096,
    max_viewport_height:     u32 = 4096,
}

// Khronos WebGLContextAttributes (WebGL 1.0 §5.2).
struct WebGlContextAttributes {
    alpha:                            bool = true,
    depth:                            bool = true,
    stencil:                          bool = true,
    antialias:                        bool = false,
    premultiplied_alpha:              bool = true,
    preserve_drawing_buffer:          bool = false,
    fail_if_major_performance_caveat: bool = false,
    desynchronized:                   bool = false,
}

enum WebGlError {
    Ok,
    InvalidArg,
    LimitExceeded,
    ContextInitFailed,
    NotInitialized,
    ContextLost,
    OutOfMemory,
    InvalidHandle,
}

enum WebGlBackend {
    AutoAngle,
    SoftwareNull,
}

enum WebGlActiveBackend {
    None,
    AngleGles3,
    AngleGles2,
    SoftwareNull,
}

enum WebGlAnglePlatform {
    Auto,
    D3D11,
    Vulkan,
    Metal,
    OpenGL,
    SwiftShader,
}

struct VertexAttribState {
    enabled:    bool = false,
    buffer:     u32  = 0,
    size:       i32  = 4,
    data_type:  u32  = GL_FLOAT,
    normalized: bool = false,
    integer:    bool = false,
    stride:     i32  = 0,
    offset:     u64  = 0,
    divisor:    u32  = 0,
}

struct BufferSlot {
    alive:              bool = false,
    generation:         u32  = 1,
    native_id:          u32  = 0,
    target:             u32  = 0,
    usage:              u32  = GL_STATIC_DRAW,
    byte_len:           u64  = 0,
    ever_bound:         bool = false,
    ever_bound_element: bool = false,
    ever_bound_other:   bool = false,
    delete_pending:     bool = false,
}

struct TextureSlot {
    alive:               bool    = false,
    generation:          u32     = 1,
    native_id:           u32     = 0,
    target:              u32     = 0,
    width:               u32     = 0,
    height:              u32     = 0,
    depth:               u32     = 1,
    internal_format:     u32     = GL_RGBA,
    bpp:                 u64     = 0,
    byte_len:            u64     = 0,
    min_filter:          u32     = GL_NEAREST_MIPMAP_LINEAR,
    mag_filter:          u32     = GL_LINEAR,
    wrap_s:              u32     = GL_REPEAT,
    wrap_t:              u32     = GL_REPEAT,
    wrap_r:              u32     = GL_REPEAT,
    base_level:          i32     = 0,
    max_level:           i32     = 1000,
    min_lod:             f32     = -1000.0,
    max_lod:             f32     = 1000.0,
    compare_mode:        u32     = GL_NONE,
    compare_func:        u32     = GL_LEQUAL,
    max_anisotropy:      f32     = 1.0,
    immutable:           bool    = false,
    ever_bound:          bool    = false,
    levels:              u32     = 0,
    defined_levels_mask: u32     = 0,
    has_mipmaps:         bool    = false,
    face_bytes:          u64[6]  = [0; 6],
    face_level_bytes:    u64[96] = [0; 96],
}

struct ShaderSlot {
    alive:          bool = false,
    generation:     u32  = 1,
    native_id:      u32  = 0,
    shader_type:    u32  = 0,
    source_len:     u32  = 0,
    compiled:       bool = false,
    compile_ok:     bool = false,
    attached_count: u32  = 0,
    delete_pending: bool = false,
}

struct ProgramSlot {
    alive:            bool = false,
    generation:       u32  = 1,
    native_id:        u32  = 0,
    vertex_shader:    u32  = 0,
    fragment_shader:  u32  = 0,
    linked:           bool = false,
    link_ok:          bool = false,
    validated:        bool = false,
    validate_ok:      bool = false,
    delete_pending:   bool = false,
    tf_buffer_mode:   u32  = GL_INTERLEAVED_ATTRIBS,
    tf_varying_count: u32  = 0,
}

struct VaoSlot {
    alive:                bool                  = false,
    generation:           u32                   = 1,
    native_id:            u32                   = 0,
    ever_bound:           bool                  = false,
    element_array_buffer: u32                   = 0,
    enabled_attrib_mask:  u32                   = 0,
    attribs:              VertexAttribState[16] = [VertexAttribState { .. }; 16],
}

struct FboSlot {
    alive:                bool     = false,
    generation:           u32      = 1,
    native_id:            u32      = 0,
    ever_bound:           bool     = false,
    color_tex:            u32      = 0,
    color_attachments:    u32[16]  = [0; 16],
    color_is_rbo:         bool[16] = [false; 16],
    depth_rbo:            u32      = 0,
    depth_is_rbo:         bool     = false,
    stencil_rbo:          u32      = 0,
    stencil_is_rbo:       bool     = false,
    depth_stencil_rbo:    u32      = 0,
    depth_stencil_is_rbo: bool     = false,
    draw_buffers: u32[16] = [
        GL_COLOR_ATTACHMENT0,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
    ],
    read_buffer: u32 = GL_COLOR_ATTACHMENT0,
    status:      u32 = GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT,
}

struct RboSlot {
    alive:           bool = false,
    generation:      u32  = 1,
    native_id:       u32  = 0,
    ever_bound:      bool = false,
    internal_format: u32  = GL_RGBA4,
    width:           u32  = 0,
    height:          u32  = 0,
    samples:         u32  = 0,
    byte_len:        u64  = 0,
}

struct SamplerSlot {
    alive:          bool = false,
    generation:     u32  = 1,
    native_id:      u32  = 0,
    min_filter:     u32  = GL_NEAREST_MIPMAP_LINEAR,
    mag_filter:     u32  = GL_LINEAR,
    wrap_s:         u32  = GL_REPEAT,
    wrap_t:         u32  = GL_REPEAT,
    wrap_r:         u32  = GL_REPEAT,
    min_lod:        f32  = -1000.0,
    max_lod:        f32  = 1000.0,
    compare_mode:   u32  = GL_NONE,
    compare_func:   u32  = GL_LEQUAL,
    max_anisotropy: f32  = 1.0,
}

struct QuerySlot {
    alive:       bool = false,
    generation:  u32  = 1,
    native_id:   u32  = 0,
    ever_bound:  bool = false,
    target:      u32  = 0,
    active:      bool = false,
    available:   bool = false,
    ended_epoch: u64  = 0,
    result:      u32  = 0,
    result_u64:  u64  = 0,
}

struct SyncSlot {
    alive:         bool = false,
    generation:    u32  = 1,
    native_id:     u32  = 0,
    condition:     u32  = GL_SYNC_GPU_COMMANDS_COMPLETE,
    flags:         u32  = 0,
    status:        u32  = GL_UNSIGNALED,
    created_epoch: u64  = 0,
}

struct TransformFeedbackSlot {
    alive:          bool    = false,
    generation:     u32     = 1,
    native_id:      u32     = 0,
    ever_bound:     bool    = false,
    active:         bool    = false,
    paused:         bool    = false,
    primitive_mode: u32     = 0,
    buffers:        u32[32] = [0; 32],
    buffer_offsets: u64[32] = [0; 32],
    buffer_sizes:   u64[32] = [0; 32],
}

root struct WebGlContext {
    initialized:                bool                   = false,
    context_lost:               bool                   = false,
    context_lost_error_pending: bool                   = false,
    native_handle:              u32                    = 0,
    webgl_version:              u32                    = 2,
    last_query_ok:              bool                   = true,
    defer_async_queries:        bool                   = false,
    event_loop_epoch:           u64                    = 1,
    max_color_attachments:      u32                    = 8,
    requested_backend:          WebGlBackend           = WebGlBackend.AutoAngle,
    requested_platform:         WebGlAnglePlatform     = WebGlAnglePlatform.Auto,
    active_backend:             WebGlActiveBackend     = WebGlActiveBackend.None,
    saved_lib_dir:              u8[>..]                = [],
    limits:                     WebGlLimits            = WebGlLimits { .. },
    attrs:                      WebGlContextAttributes = WebGlContextAttributes { .. },
    width:                      u32                    = 0,
    height:                     u32                    = 0,
    vram_bytes:                 u64                    = 0,
    framebuffer_bytes:          u64                    = 0,
    last_error:                 u32                    = GL_NO_ERROR,

    ext_anisotropic:              bool = false,
    ext_debug_renderer_info:      bool = false,
    ext_lose_context:             bool = false,
    ext_parallel_shader_compile:  bool = false,
    ext_multi_draw:               bool = false,
    ext_disjoint_timer_query:     bool = false,
    ext_color_buffer_float:       bool = false,
    ext_color_buffer_half_float:  bool = false,
    ext_texture_float_linear:     bool = false,
    ext_oes_vao:                  bool = false,
    ext_standard_derivatives:     bool = false,
    ext_instanced_arrays:         bool = false,
    ext_oes_texture_half_float:   bool = false,
    ext_oes_texture_float:        bool = false,
    ext_webgl_color_buffer_float: bool = false,
    ext_float_blend:              bool = false,

    live_buffers:  u32 = 0,
    live_textures: u32 = 0,
    live_shaders:  u32 = 0,
    live_programs: u32 = 0,
    live_vaos:     u32 = 0,
    live_fbos:     u32 = 0,
    live_rbos:     u32 = 0,
    live_samplers: u32 = 0,
    live_queries:  u32 = 0,
    live_syncs:    u32 = 0,
    live_tfbs:     u32 = 0,

    viewport_x: i32 = 0,
    viewport_y: i32 = 0,
    viewport_w: i32 = 0,
    viewport_h: i32 = 0,
    scissor_x:  i32 = 0,
    scissor_y:  i32 = 0,
    scissor_w:  i32 = 0,
    scissor_h:  i32 = 0,

    clear_r:       f32 = 0.0,
    clear_g:       f32 = 0.0,
    clear_b:       f32 = 0.0,
    clear_a:       f32 = 0.0,
    clear_depth:   f32 = 1.0,
    clear_stencil: i32 = 0,

    blend_enabled:                         bool = false,
    depth_test_enabled:                    bool = false,
    stencil_test_enabled:                  bool = false,
    cull_face_enabled:                     bool = false,
    scissor_test_enabled:                  bool = false,
    dither_enabled:                        bool = true,
    polygon_offset_fill_enabled:           bool = false,
    sample_alpha_to_coverage_enabled:      bool = false,
    sample_coverage_enabled:               bool = false,
    rasterizer_discard_enabled:            bool = false,
    primitive_restart_fixed_index_enabled: bool = false,

    color_mask_r:       bool = true,
    color_mask_g:       bool = true,
    color_mask_b:       bool = true,
    color_mask_a:       bool = true,
    depth_mask:         bool = true,
    stencil_mask_front: u32  = 0xFFFFFFFF,
    stencil_mask_back:  u32  = 0xFFFFFFFF,

    blend_src_rgb:   u32 = GL_ONE,
    blend_dst_rgb:   u32 = GL_ZERO,
    blend_src_alpha: u32 = GL_ONE,
    blend_dst_alpha: u32 = GL_ZERO,
    blend_eq_rgb:    u32 = GL_FUNC_ADD,
    blend_eq_alpha:  u32 = GL_FUNC_ADD,
    blend_color_r:   f32 = 0.0,
    blend_color_g:   f32 = 0.0,
    blend_color_b:   f32 = 0.0,
    blend_color_a:   f32 = 0.0,

    depth_func_mode: u32 = GL_LESS,
    cull_face_mode:  u32 = GL_BACK,
    front_face_mode: u32 = GL_CCW,

    stencil_func_front:       u32 = GL_ALWAYS,
    stencil_ref_front:        i32 = 0,
    stencil_value_mask_front: u32 = 0xFFFFFFFF,
    stencil_func_back:        u32 = GL_ALWAYS,
    stencil_ref_back:         i32 = 0,
    stencil_value_mask_back:  u32 = 0xFFFFFFFF,
    stencil_fail_front:       u32 = GL_KEEP,
    stencil_zfail_front:      u32 = GL_KEEP,
    stencil_zpass_front:      u32 = GL_KEEP,
    stencil_fail_back:        u32 = GL_KEEP,
    stencil_zfail_back:       u32 = GL_KEEP,
    stencil_zpass_back:       u32 = GL_KEEP,

    depth_near:               f32  = 0.0,
    depth_far:                f32  = 1.0,
    polygon_offset_factor:    f32  = 0.0,
    polygon_offset_units:     f32  = 0.0,
    line_width:               f32  = 1.0,
    sample_coverage_value:    f32  = 1.0,
    sample_coverage_invert:   bool = false,
    generate_mipmap_hint:     u32  = GL_DONT_CARE,
    fragment_derivative_hint: u32  = GL_DONT_CARE,

    pack_alignment:               i32  = 4,
    pack_row_length:              i32  = 0,
    pack_skip_pixels:             i32  = 0,
    pack_skip_rows:               i32  = 0,
    unpack_alignment:             i32  = 4,
    unpack_row_length:            i32  = 0,
    unpack_skip_pixels:           i32  = 0,
    unpack_skip_rows:             i32  = 0,
    unpack_image_height:          i32  = 0,
    unpack_skip_images:           i32  = 0,
    unpack_flip_y:                bool = false,
    unpack_premultiply_alpha:     bool = false,
    unpack_colorspace_conversion: u32  = GL_BROWSER_DEFAULT_WEBGL,

    read_buffer_mode: u32 = GL_BACK,
    draw_buffers: u32[16] = [
        GL_BACK,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
        GL_NONE,
    ],

    active_tex_unit:                 u32  = 0,
    bound_array_buffer:              u32  = 0,
    bound_element_array_buffer:      u32  = 0,
    bound_uniform_buffer:            u32  = 0,
    bound_copy_read_buffer:          u32  = 0,
    bound_copy_write_buffer:         u32  = 0,
    bound_pixel_pack_buffer:         u32  = 0,
    bound_pixel_unpack_buffer:       u32  = 0,
    bound_transform_feedback_buffer: u32  = 0,
    bound_program:                   u32  = 0,
    bound_vao:                       u32  = 0,
    bound_draw_fbo:                  u32  = 0,
    bound_read_fbo:                  u32  = 0,
    bound_rbo:                       u32  = 0,
    bound_tfb:                       u32  = 0,
    default_tfb_active:              bool = false,
    default_tfb_paused:              bool = false,
    default_tfb_primitive_mode:      u32  = 0,

    active_query_any_samples:              u32 = 0,
    active_query_any_samples_conservative: u32 = 0,
    active_query_tf_primitives:            u32 = 0,
    active_query_time_elapsed:             u32 = 0,

    default_vao_enabled_attribs: u32                   = 0,
    default_vao_attribs:         VertexAttribState[16] = [VertexAttribState { .. }; 16],
    current_vertex_attrib_f:     f32[64]               = [0.0; 64],
    current_vertex_attrib_i:     i32[64]               = [0; 64],
    current_vertex_attrib_u:     u32[64]               = [0; 64],

    indexed_ubo_buffers: u32[32] = [0; 32],
    indexed_ubo_offsets: u64[32] = [0; 32],
    indexed_ubo_sizes:   u64[32] = [0; 32],
    indexed_tfb_buffers: u32[32] = [0; 32],
    indexed_tfb_offsets: u64[32] = [0; 32],
    indexed_tfb_sizes:   u64[32] = [0; 32],

    bound_tex_2d:       u32[32] = [0; 32],
    bound_tex_cube:     u32[32] = [0; 32],
    bound_tex_3d:       u32[32] = [0; 32],
    bound_tex_2d_array: u32[32] = [0; 32],
    bound_samplers:     u32[32] = [0; 32],

    buffers:  BufferSlot[>..]            = [],
    textures: TextureSlot[>..]           = [],
    shaders:  ShaderSlot[>..]            = [],
    programs: ProgramSlot[>..]           = [],
    vaos:     VaoSlot[>..]               = [],
    fbos:     FboSlot[>..]               = [],
    rbos:     RboSlot[>..]               = [],
    samplers: SamplerSlot[>..]           = [],
    queries:  QuerySlot[>..]             = [],
    syncs:    SyncSlot[>..]              = [],
    tfbs:     TransformFeedbackSlot[>..] = [],
}

// ---- Generational handle helpers -------------------------------------------

// Encodes a 1-based slot index and 16-bit non-zero generation into a handle.
fn encode_handle(slot_index: i64, generation: u32) -> u32 {
    let gen16 = if (generation & 0xFFFF) == 0 { 1 } else { generation & 0xFFFF };
    return (gen16 << 16) | ((slot_index as! u32 + 1) & WEBGL_SLOT_INDEX_MASK);
}

// Decodes a generational handle into `(slot_index, generation, valid_shape)`.
fn decode_handle(handle: u32) -> i64, u32, bool {
    guard handle != WEBGL_HANDLE_NONE else { return -1, 0, false; }
    let raw_idx = handle & WEBGL_SLOT_INDEX_MASK;
    let gen = handle >> 16;
    guard raw_idx > 0 && gen > 0 else { return -1, 0, false; }
    return raw_idx - 1, gen, true;
}

// Advances a slot generation counter while skipping 0.
fn next_generation(gen: u32) -> u32 {
    let n = (gen + 1) & 0xFFFF;
    return if n == 0 { 1 } else { n };
}

// Records the first GL error per WebGL 1.0 §5.14.1 sticky-error semantics.
fn record_gl_error(ctx: WebGlContext&, code: u32) {
    if ctx.last_error == GL_NO_ERROR && code != GL_NO_ERROR {
        ctx.last_error = code;
    }
}

// Checks whether replacing `old_bytes` with `new_bytes` stays within `max_vram_bytes`.
fn vram_can_replace(ctx: WebGlContext&, old_bytes: u64, new_bytes: u64) -> bool {
    let base = if ctx.vram_bytes >= old_bytes { ctx.vram_bytes - old_bytes } else { 0 };
    if new_bytes > ctx.limits.max_vram_bytes {
        return false;
    }
    return base <= ctx.limits.max_vram_bytes - new_bytes;
}

// Updates `ctx.vram_bytes` when replacing `old_bytes` with `new_bytes`.
fn vram_apply_replace(ctx: WebGlContext&, old_bytes: u64, new_bytes: u64) {
    let base = if ctx.vram_bytes >= old_bytes { ctx.vram_bytes - old_bytes } else { 0 };
    ctx.vram_bytes = base + new_bytes;
}

fn context_ready(ctx: WebGlContext&) -> bool {
    return ctx.initialized && !ctx.context_lost;
}

fn is_webgl2_context(ctx: WebGlContext&) -> bool {
    return ctx.webgl_version >= 2 &&
        (ctx.active_backend == WebGlActiveBackend.AngleGles3 ||
            ctx.active_backend == WebGlActiveBackend.SoftwareNull);
}

fn is_same_ctx_deleted_handle(handle: u32, table_len: i64) -> bool {
    guard handle != WEBGL_HANDLE_NONE && handle != WEBGL_FOREIGN_HANDLE else { return false; }
    let idx, gen, ok = decode_handle(handle);
    return ok && idx >= 0 && idx < table_len && gen < 0x8000;
}

fn is_power_of_two(v: i32) -> bool {
    return v > 0 && ((v as u32) & ((v as u32) - 1)) == 0;
}

fn webgl_angle_platform_name(p: WebGlAnglePlatform) -> const u8[:] {
    match p {
        Auto => { return "Auto"; },
        D3D11 => { return "D3D11"; },
        Vulkan => { return "Vulkan"; },
        Metal => { return "Metal"; },
        OpenGL => { return "OpenGL"; },
        SwiftShader => { return "SwiftShader"; },
    }
}

fn webgl_error_name(err: WebGlError) -> const u8[:] {
    match err {
        Ok => { return "Ok"; },
        InvalidArg => { return "InvalidArg"; },
        LimitExceeded => { return "LimitExceeded"; },
        ContextInitFailed => { return "ContextInitFailed"; },
        NotInitialized => { return "NotInitialized"; },
        ContextLost => { return "ContextLost"; },
        OutOfMemory => { return "OutOfMemory"; },
        InvalidHandle => { return "InvalidHandle"; },
    }
}

fn webgl_active_backend_name(b: WebGlActiveBackend) -> const u8[:] {
    match b {
        None => { return "None"; },
        AngleGles3 => { return "AngleGles3"; },
        AngleGles2 => { return "AngleGles2"; },
        SoftwareNull => { return "SoftwareNull"; },
    }
}

// ---- Handle lookup helpers -------------------------------------------------

fn lookup_buffer(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.buffers.len else { return -1, false; }
    let slot .= ctx.buffers[idx];
    guard slot.alive && !slot.delete_pending && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_buffer_retained(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.buffers.len else { return -1, false; }
    let slot .= ctx.buffers[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_texture(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.textures.len else { return -1, false; }
    let slot .= ctx.textures[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_shader(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.shaders.len else { return -1, false; }
    let slot .= ctx.shaders[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_program(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.programs.len else { return -1, false; }
    let slot .= ctx.programs[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_vao(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.vaos.len else { return -1, false; }
    let slot .= ctx.vaos[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_fbo(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.fbos.len else { return -1, false; }
    let slot .= ctx.fbos[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_rbo(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.rbos.len else { return -1, false; }
    let slot .= ctx.rbos[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_sampler(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.samplers.len else { return -1, false; }
    let slot .= ctx.samplers[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_query(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.queries.len else { return -1, false; }
    let slot .= ctx.queries[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_sync(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.syncs.len else { return -1, false; }
    let slot .= ctx.syncs[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

fn lookup_tfb(ctx: WebGlContext&, handle: u32) -> i64, bool {
    let idx, gen, ok = decode_handle(handle);
    guard ok && idx >= 0 && idx < ctx.tfbs.len else { return -1, false; }
    let slot .= ctx.tfbs[idx];
    guard slot.alive && slot.generation == gen else { return -1, false; }
    return idx, true;
}

// ---- Active binding lookup helpers -----------------------------------------

fn current_element_array_buffer(ctx: WebGlContext&) -> u32 {
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            return ctx.vaos[vidx].element_array_buffer;
        }
    }
    return ctx.bound_element_array_buffer;
}

fn bound_buffer_for_target(ctx: WebGlContext&, target: u32) -> u32 {
    if target == GL_ARRAY_BUFFER { return ctx.bound_array_buffer; }
    if target == GL_ELEMENT_ARRAY_BUFFER { return current_element_array_buffer(ctx); }
    if target == GL_UNIFORM_BUFFER { return ctx.bound_uniform_buffer; }
    if target == GL_COPY_READ_BUFFER { return ctx.bound_copy_read_buffer; }
    if target == GL_COPY_WRITE_BUFFER { return ctx.bound_copy_write_buffer; }
    if target == GL_PIXEL_PACK_BUFFER { return ctx.bound_pixel_pack_buffer; }
    if target == GL_PIXEL_UNPACK_BUFFER { return ctx.bound_pixel_unpack_buffer; }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER { return ctx.bound_transform_feedback_buffer; }
    return WEBGL_HANDLE_NONE;
}

fn bound_texture_for_target(ctx: WebGlContext&, target: u32) -> u32 {
    let u = ctx.active_tex_unit as i64;
    if target == GL_TEXTURE_2D { return ctx.bound_tex_2d[u]; }
    if target == GL_TEXTURE_CUBE_MAP ||
        (target >= GL_TEXTURE_CUBE_MAP_POSITIVE_X && target <= GL_TEXTURE_CUBE_MAP_NEGATIVE_Z) {
        return ctx.bound_tex_cube[u];
    }
    if target == GL_TEXTURE_3D { return ctx.bound_tex_3d[u]; }
    if target == GL_TEXTURE_2D_ARRAY { return ctx.bound_tex_2d_array[u]; }
    return WEBGL_HANDLE_NONE;
}

// ---- Shared validation & sizing helpers ------------------------------------

fn is_valid_buffer_target(target: u32) -> bool {
    return target == GL_ARRAY_BUFFER || target == GL_ELEMENT_ARRAY_BUFFER ||
        target == GL_UNIFORM_BUFFER || target == GL_COPY_READ_BUFFER ||
        target == GL_COPY_WRITE_BUFFER || target == GL_PIXEL_PACK_BUFFER ||
        target == GL_PIXEL_UNPACK_BUFFER || target == GL_TRANSFORM_FEEDBACK_BUFFER;
}

fn is_valid_buffer_usage(usage: u32) -> bool {
    return usage == GL_STREAM_DRAW || usage == GL_STREAM_READ || usage == GL_STREAM_COPY ||
        usage == GL_STATIC_DRAW || usage == GL_STATIC_READ || usage == GL_STATIC_COPY ||
        usage == GL_DYNAMIC_DRAW || usage == GL_DYNAMIC_READ || usage == GL_DYNAMIC_COPY;
}

fn is_valid_texture_target(target: u32) -> bool {
    return target == GL_TEXTURE_2D || target == GL_TEXTURE_CUBE_MAP ||
        target == GL_TEXTURE_3D || target == GL_TEXTURE_2D_ARRAY;
}

fn is_valid_tex_image_2d_target(target: u32) -> bool {
    return target == GL_TEXTURE_2D ||
        (target >= GL_TEXTURE_CUBE_MAP_POSITIVE_X && target <= GL_TEXTURE_CUBE_MAP_NEGATIVE_Z);
}

fn is_valid_tex_image_3d_target(target: u32) -> bool {
    return target == GL_TEXTURE_3D || target == GL_TEXTURE_2D_ARRAY;
}

fn is_valid_draw_mode(mode: u32) -> bool {
    return mode <= GL_TRIANGLE_FAN;
}

fn is_valid_fbo_target(target: u32) -> bool {
    return target == GL_FRAMEBUFFER || target == GL_DRAW_FRAMEBUFFER || target == GL_READ_FRAMEBUFFER;
}

fn is_valid_fbo_target_for_ctx(ctx: WebGlContext&, target: u32) -> bool {
    if target == GL_FRAMEBUFFER { return true; }
    if !is_webgl2_context(ctx) { return false; }
    return target == GL_DRAW_FRAMEBUFFER || target == GL_READ_FRAMEBUFFER;
}

fn is_valid_fbo_attachment(att: u32) -> bool {
    return (att >= GL_COLOR_ATTACHMENT0 && att <= GL_COLOR_ATTACHMENT15) ||
        att == GL_DEPTH_ATTACHMENT || att == GL_STENCIL_ATTACHMENT ||
        att == GL_DEPTH_STENCIL_ATTACHMENT;
}

fn is_valid_fbo_attachment_for_ctx(ctx: WebGlContext&, att: u32) -> bool {
    if att == GL_COLOR_ATTACHMENT0 || att == GL_DEPTH_ATTACHMENT ||
        att == GL_STENCIL_ATTACHMENT || att == GL_DEPTH_STENCIL_ATTACHMENT {
        return true;
    }
    if !is_webgl2_context(ctx) { return false; }
    let max_att = if ctx.max_color_attachments > 0 { ctx.max_color_attachments } else { 1 };
    return att > GL_COLOR_ATTACHMENT0 && att < GL_COLOR_ATTACHMENT0 + max_att;
}

fn is_valid_buffer_target_for_ctx(ctx: WebGlContext&, target: u32) -> bool {
    if target == GL_ARRAY_BUFFER || target == GL_ELEMENT_ARRAY_BUFFER { return true; }
    if !is_webgl2_context(ctx) { return false; }
    return is_valid_buffer_target(target);
}

fn is_valid_texture_target_for_ctx(ctx: WebGlContext&, target: u32) -> bool {
    if target == GL_TEXTURE_2D || target == GL_TEXTURE_CUBE_MAP { return true; }
    if !is_webgl2_context(ctx) { return false; }
    return target == GL_TEXTURE_3D || target == GL_TEXTURE_2D_ARRAY;
}

fn is_tfb_active_unpaused(ctx: WebGlContext&) -> bool {
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        return ctx.default_tfb_active && !ctx.default_tfb_paused;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    return tok && ctx.tfbs[tidx].active && !ctx.tfbs[tidx].paused;
}

fn is_valid_blend_factor(f: u32) -> bool {
    return f == GL_ZERO || f == GL_ONE ||
        (f >= GL_SRC_COLOR && f <= GL_SRC_ALPHA_SATURATE) ||
        (f >= GL_CONSTANT_COLOR && f <= GL_ONE_MINUS_CONSTANT_ALPHA);
}

fn is_valid_blend_equation(eq: u32) -> bool {
    return eq == GL_FUNC_ADD || eq == GL_FUNC_SUBTRACT || eq == GL_FUNC_REVERSE_SUBTRACT ||
        eq == GL_MIN || eq == GL_MAX;
}

fn is_valid_depth_func(f: u32) -> bool {
    return f >= GL_NEVER && f <= GL_ALWAYS;
}

fn is_valid_stencil_op(op: u32) -> bool {
    return op == GL_ZERO || op == GL_KEEP || op == GL_REPLACE || op == GL_INCR ||
        op == GL_DECR || op == GL_INVERT || op == GL_INCR_WRAP || op == GL_DECR_WRAP;
}

fn is_valid_attrib_type(t: u32) -> bool {
    return t == GL_BYTE || t == GL_UNSIGNED_BYTE || t == GL_SHORT ||
        t == GL_UNSIGNED_SHORT || t == GL_FLOAT || t == GL_HALF_FLOAT ||
        t == GL_INT || t == GL_UNSIGNED_INT ||
        t == GL_INT_2_10_10_10_REV || t == GL_UNSIGNED_INT_2_10_10_10_REV;
}

fn is_valid_integer_attrib_type(t: u32) -> bool {
    return t == GL_BYTE || t == GL_UNSIGNED_BYTE || t == GL_SHORT ||
        t == GL_UNSIGNED_SHORT || t == GL_INT || t == GL_UNSIGNED_INT;
}

fn is_valid_query_target(target: u32) -> bool {
    return target == GL_ANY_SAMPLES_PASSED || target == GL_ANY_SAMPLES_PASSED_CONSERVATIVE ||
        target == GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN;
}

fn index_type_byte_size(t: u32) -> u64 {
    if t == GL_UNSIGNED_BYTE { return 1; }
    if t == GL_UNSIGNED_SHORT { return 2; }
    if t == GL_UNSIGNED_INT { return 4; }
    return 0;
}

fn attrib_type_byte_size(t: u32) -> u64 {
    if t == GL_BYTE || t == GL_UNSIGNED_BYTE { return 1; }
    if t == GL_SHORT || t == GL_UNSIGNED_SHORT || t == GL_HALF_FLOAT { return 2; }
    if t == GL_INT || t == GL_UNSIGNED_INT || t == GL_FLOAT ||
        t == GL_INT_2_10_10_10_REV || t == GL_UNSIGNED_INT_2_10_10_10_REV {
        return 4;
    }
    return 0;
}

fn format_component_count(format: u32) -> i64 {
    if format == GL_ALPHA || format == GL_LUMINANCE || format == GL_RED ||
        format == GL_RED_INTEGER || format == GL_DEPTH_COMPONENT {
        return 1;
    }
    if format == GL_LUMINANCE_ALPHA || format == GL_RG || format == GL_RG_INTEGER ||
        format == GL_DEPTH_STENCIL {
        return 2;
    }
    if format == GL_RGB || format == GL_RGB_INTEGER {
        return 3;
    }
    if format == GL_RGBA || format == GL_RGBA_INTEGER {
        return 4;
    }
    return 0;
}

fn pixel_type_bpc(pixel_type: u32) -> i64 {
    if pixel_type == GL_UNSIGNED_BYTE || pixel_type == GL_BYTE { return 1; }
    if pixel_type == GL_UNSIGNED_SHORT || pixel_type == GL_SHORT ||
        pixel_type == GL_HALF_FLOAT || pixel_type == GL_HALF_FLOAT_OES {
        return 2;
    }
    if pixel_type == GL_UNSIGNED_INT || pixel_type == GL_INT || pixel_type == GL_FLOAT {
        return 4;
    }
    return 0;
}

fn tex_bytes_per_pixel(format: u32, pixel_type: u32) -> u64 {
    if pixel_type == GL_UNSIGNED_SHORT_4_4_4_4 || pixel_type == GL_UNSIGNED_SHORT_5_5_5_1 ||
        pixel_type == GL_UNSIGNED_SHORT_5_6_5 {
        return 2;
    }
    if pixel_type == GL_UNSIGNED_INT_2_10_10_10_REV || pixel_type == GL_UNSIGNED_INT_24_8 ||
        pixel_type == GL_UNSIGNED_INT_10F_11F_11F_REV || pixel_type == GL_UNSIGNED_INT_5_9_9_9_REV {
        return 4;
    }
    if pixel_type == GL_FLOAT_32_UNSIGNED_INT_24_8_REV {
        return 8;
    }
    let comps = format_component_count(format);
    let bpc = pixel_type_bpc(pixel_type);
    if comps <= 0 || bpc <= 0 {
        return 0;
    }
    return (comps * bpc) as u64;
}

fn sized_format_bpp_small(fmt: u32) -> u64 {
    if fmt == GL_STENCIL_INDEX8 || fmt == GL_R8 || fmt == GL_R8_SNORM ||
        fmt == GL_R8I || fmt == GL_R8UI || fmt == GL_ALPHA || fmt == GL_LUMINANCE {
        return 1;
    }
    if fmt == GL_RGBA4 || fmt == GL_RGB5_A1 || fmt == GL_RGB565 || fmt == GL_DEPTH_COMPONENT16 ||
        fmt == GL_RG8 || fmt == GL_RG8_SNORM || fmt == GL_RG8I || fmt == GL_RG8UI ||
        fmt == GL_R16F || fmt == GL_R16I || fmt == GL_R16UI || fmt == GL_LUMINANCE_ALPHA {
        return 2;
    }
    if fmt == GL_RGB || fmt == GL_RGB8 || fmt == GL_RGB8_SNORM || fmt == GL_SRGB8 ||
        fmt == GL_RGB8I || fmt == GL_RGB8UI || fmt == GL_DEPTH_COMPONENT24 {
        return 3;
    }
    return 0;
}

fn sized_format_bpp_large(fmt: u32) -> u64 {
    if fmt == GL_RGBA || fmt == GL_RGBA8 || fmt == GL_RGBA8_SNORM || fmt == GL_SRGB8_ALPHA8 ||
        fmt == GL_RGBA8I || fmt == GL_RGBA8UI || fmt == GL_RGB10_A2 || fmt == GL_RGB10_A2UI ||
        fmt == GL_R11F_G11F_B10F || fmt == GL_RGB9_E5 || fmt == GL_RG16F || fmt == GL_RG16I ||
        fmt == GL_RG16UI || fmt == GL_R32F || fmt == GL_R32I || fmt == GL_R32UI ||
        fmt == GL_DEPTH_COMPONENT32F || fmt == GL_DEPTH24_STENCIL8 || fmt == GL_DEPTH_STENCIL {
        return 4;
    }
    if fmt == GL_RGB16F || fmt == GL_RGB16I || fmt == GL_RGB16UI {
        return 6;
    }
    if fmt == GL_DEPTH32F_STENCIL8 || fmt == GL_RGBA16F || fmt == GL_RGBA16I ||
        fmt == GL_RGBA16UI || fmt == GL_RG32F || fmt == GL_RG32I || fmt == GL_RG32UI {
        return 8;
    }
    if fmt == GL_RGB32F || fmt == GL_RGB32I || fmt == GL_RGB32UI {
        return 12;
    }
    if fmt == GL_RGBA32F || fmt == GL_RGBA32I || fmt == GL_RGBA32UI {
        return 16;
    }
    return 0;
}

fn internal_format_bytes_per_pixel(internal_format: u32) -> u64 {
    let small = sized_format_bpp_small(internal_format);
    if small > 0 {
        return small;
    }
    return sized_format_bpp_large(internal_format);
}

fn rbo_bytes_per_pixel(internal_format: u32) -> u64 {
    return internal_format_bytes_per_pixel(internal_format);
}
