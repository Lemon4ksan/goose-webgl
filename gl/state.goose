// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 2.0 resource limits, error/backend enums, SoA handle slots, and
// tracked context state (`root struct WebGlContext`).
namespace webgl;

import .constants;

const WEBGL_HANDLE_NONE:        u32 = 0;
const WEBGL_MAX_TEX_UNITS:      u32 = 32;
const WEBGL_MAX_VERTEX_ATTRIBS: u32 = 16;
const WEBGL_SLOT_INDEX_MASK:    u32 = 0x0000FFFF;
const WEBGL_MAX_SLOTS_PER_KIND: u32 = 65534;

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
    max_vram_bytes:          u64 = 256 * 1024 * 1024,
    max_shader_source_bytes: u32 = 256 * 1024,
    max_draw_count:          u32 = 16 * 1024 * 1024,
    max_viewport_width:      u32 = 4096,
    max_viewport_height:     u32 = 4096,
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

struct BufferSlot {
    alive:      bool = false,
    generation: u32  = 1,
    native_id:  u32  = 0,
    target:     u32  = 0,
    usage:      u32  = GL_STATIC_DRAW,
    byte_len:   u64  = 0,
}

struct TextureSlot {
    alive:           bool = false,
    generation:      u32  = 1,
    native_id:       u32  = 0,
    target:          u32  = 0,
    width:           u32  = 0,
    height:          u32  = 0,
    internal_format: u32  = GL_RGBA,
    byte_len:        u64  = 0,
    min_filter:      u32  = GL_NEAREST_MIPMAP_LINEAR,
    mag_filter:      u32  = GL_LINEAR,
    wrap_s:          u32  = GL_REPEAT,
    wrap_t:          u32  = GL_REPEAT,
    has_mipmaps:     bool = false,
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
}

struct ProgramSlot {
    alive:           bool = false,
    generation:      u32  = 1,
    native_id:       u32  = 0,
    vertex_shader:   u32  = 0,
    fragment_shader: u32  = 0,
    linked:          bool = false,
    link_ok:         bool = false,
}

struct VaoSlot {
    alive:                bool = false,
    generation:           u32  = 1,
    native_id:            u32  = 0,
    element_array_buffer: u32  = 0,
    enabled_attrib_mask:  u32  = 0,
}

struct FboSlot {
    alive:             bool = false,
    generation:        u32  = 1,
    native_id:         u32  = 0,
    color_tex:         u32  = 0,
    depth_rbo:         u32  = 0,
    stencil_rbo:       u32  = 0,
    depth_stencil_rbo: u32  = 0,
    status:            u32  = GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT,
}

struct RboSlot {
    alive:           bool = false,
    generation:      u32  = 1,
    native_id:       u32  = 0,
    internal_format: u32  = GL_RGBA4,
    width:           u32  = 0,
    height:          u32  = 0,
    byte_len:        u64  = 0,
}

struct SamplerSlot {
    alive:      bool = false,
    generation: u32  = 1,
    native_id:  u32  = 0,
    min_filter: u32  = GL_NEAREST_MIPMAP_LINEAR,
    mag_filter: u32  = GL_LINEAR,
    wrap_s:     u32  = GL_REPEAT,
    wrap_t:     u32  = GL_REPEAT,
}

root struct WebGlContext {
    initialized:       bool               = false,
    native_handle:     u32                = 0,
    requested_backend: WebGlBackend       = WebGlBackend.AutoAngle,
    active_backend:    WebGlActiveBackend = WebGlActiveBackend.None,
    limits:            WebGlLimits        = WebGlLimits { .. },
    width:             u32                = 0,
    height:            u32                = 0,
    vram_bytes:        u64                = 0,
    framebuffer_bytes: u64                = 0,
    last_error:        u32                = GL_NO_ERROR,

    live_buffers:  u32 = 0,
    live_textures: u32 = 0,
    live_shaders:  u32 = 0,
    live_programs: u32 = 0,
    live_vaos:     u32 = 0,
    live_fbos:     u32 = 0,
    live_rbos:     u32 = 0,
    live_samplers: u32 = 0,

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

    blend_enabled:               bool = false,
    depth_test_enabled:          bool = false,
    stencil_test_enabled:        bool = false,
    cull_face_enabled:           bool = false,
    scissor_test_enabled:        bool = false,
    dither_enabled:              bool = true,
    polygon_offset_fill_enabled: bool = false,

    blend_src_rgb:   u32 = GL_ONE,
    blend_dst_rgb:   u32 = GL_ZERO,
    blend_src_alpha: u32 = GL_ONE,
    blend_dst_alpha: u32 = GL_ZERO,
    depth_func_mode: u32 = GL_LESS,
    cull_face_mode:  u32 = GL_BACK,
    front_face_mode: u32 = GL_CCW,

    active_tex_unit:             u32 = 0,
    bound_array_buffer:          u32 = 0,
    bound_element_array_buffer:  u32 = 0,
    bound_uniform_buffer:        u32 = 0,
    bound_copy_read_buffer:      u32 = 0,
    bound_copy_write_buffer:     u32 = 0,
    bound_program:               u32 = 0,
    bound_vao:                   u32 = 0,
    bound_draw_fbo:              u32 = 0,
    bound_read_fbo:              u32 = 0,
    bound_rbo:                   u32 = 0,
    default_vao_enabled_attribs: u32 = 0,

    bound_tex_2d:       u32[32] = [0; 32],
    bound_tex_cube:     u32[32] = [0; 32],
    bound_tex_3d:       u32[32] = [0; 32],
    bound_tex_2d_array: u32[32] = [0; 32],
    bound_samplers:     u32[32] = [0; 32],

    buffers:  BufferSlot[>..]  = [],
    textures: TextureSlot[>..] = [],
    shaders:  ShaderSlot[>..]  = [],
    programs: ProgramSlot[>..] = [],
    vaos:     VaoSlot[>..]     = [],
    fbos:     FboSlot[>..]     = [],
    rbos:     RboSlot[>..]     = [],
    samplers: SamplerSlot[>..] = [],
}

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
