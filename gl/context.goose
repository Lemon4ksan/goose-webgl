// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 context lifecycle, resource handle management, strict slice
// bounds and VRAM ceiling enforcement, draw commands, and RGBA readback.
namespace webgl;

import .constants;
import .state;

// ---- C11 bridge extern declarations (shim/angle_bridge.c) ------------------

extern fn native_probe_angle(lib_dir: const u8[:]) -> i32 = "webgl_bridge_probe_angle";
extern fn native_create_context(
    width:              u32,
    height:             u32,
    requested_backend:  i32,
    lib_dir:            const u8[:],
    out_active_backend: i32&,
) -> u32 = "webgl_bridge_create_context";
extern fn native_destroy_context(handle: u32) = "webgl_bridge_destroy_context";
extern fn native_resize(handle: u32, width: u32, height: u32) -> i32 = "webgl_bridge_resize";
extern fn native_make_current(handle: u32) -> i32 = "webgl_bridge_make_current";
extern fn native_get_error(handle: u32) -> u32 = "webgl_bridge_get_error";

extern fn native_create_buffer(handle: u32) -> u32 = "webgl_bridge_create_buffer";
extern fn native_delete_buffer(handle: u32, id: u32) = "webgl_bridge_delete_buffer";
extern fn native_bind_buffer(handle: u32, target: u32, id: u32) = "webgl_bridge_bind_buffer";
extern fn native_buffer_data(
    handle:   u32,
    target:   u32,
    byte_len: u64,
    data:     const u8[:],
    usage:    u32,
) = "webgl_bridge_buffer_data";
extern fn native_buffer_sub_data(
    handle: u32,
    target: u32,
    offset: u64,
    data:   const u8[:],
) = "webgl_bridge_buffer_sub_data";

extern fn native_create_shader(handle: u32, shader_type: u32) -> u32 = "webgl_bridge_create_shader";
extern fn native_delete_shader(handle: u32, id: u32) = "webgl_bridge_delete_shader";
extern fn native_shader_source(handle: u32, id: u32, src: const u8[:]) = "webgl_bridge_shader_source";
extern fn native_compile_shader(handle: u32, id: u32) -> i32 = "webgl_bridge_compile_shader";
extern fn native_get_shader_info_log(
    handle: u32,
    id:     u32,
    dst:    u8[:],
) -> i32 = "webgl_bridge_get_shader_info_log";

extern fn native_create_program(handle: u32) -> u32 = "webgl_bridge_create_program";
extern fn native_delete_program(handle: u32, id: u32) = "webgl_bridge_delete_program";
extern fn native_attach_shader(handle: u32, prog_id: u32, shader_id: u32) = "webgl_bridge_attach_shader";
extern fn native_link_program(handle: u32, prog_id: u32) -> i32 = "webgl_bridge_link_program";
extern fn native_get_program_info_log(
    handle:  u32,
    prog_id: u32,
    dst:     u8[:],
) -> i32 = "webgl_bridge_get_program_info_log";
extern fn native_use_program(handle: u32, prog_id: u32) = "webgl_bridge_use_program";
extern fn native_get_attrib_location(
    handle:  u32,
    prog_id: u32,
    name:    const u8[:],
) -> i32 = "webgl_bridge_get_attrib_location";
extern fn native_get_uniform_location(
    handle:  u32,
    prog_id: u32,
    name:    const u8[:],
) -> i32 = "webgl_bridge_get_uniform_location";

extern fn native_uniform1i(handle: u32, loc: i32, v0: i32) = "webgl_bridge_uniform1i";
extern fn native_uniform1f(handle: u32, loc: i32, v0: f32) = "webgl_bridge_uniform1f";
extern fn native_uniform2f(handle: u32, loc: i32, v0: f32, v1: f32) = "webgl_bridge_uniform2f";
extern fn native_uniform3f(
    handle: u32,
    loc:    i32,
    v0:     f32,
    v1:     f32,
    v2:     f32,
) = "webgl_bridge_uniform3f";
extern fn native_uniform4f(
    handle: u32,
    loc:    i32,
    v0:     f32,
    v1:     f32,
    v2:     f32,
    v3:     f32,
) = "webgl_bridge_uniform4f";
extern fn native_uniform_matrix4fv(
    handle:    u32,
    loc:       i32,
    transpose: i32,
    value:     const f32[:],
) = "webgl_bridge_uniform_matrix4fv";

extern fn native_create_texture(handle: u32) -> u32 = "webgl_bridge_create_texture";
extern fn native_delete_texture(handle: u32, id: u32) = "webgl_bridge_delete_texture";
extern fn native_active_texture(handle: u32, unit_enum: u32) = "webgl_bridge_active_texture";
extern fn native_bind_texture(handle: u32, target: u32, id: u32) = "webgl_bridge_bind_texture";
extern fn native_tex_image_2d(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pixels:          const u8[:],
) = "webgl_bridge_tex_image_2d";
extern fn native_tex_sub_image_2d(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pixels:     const u8[:],
) = "webgl_bridge_tex_sub_image_2d";
extern fn native_tex_parameteri(
    handle: u32,
    target: u32,
    pname:  u32,
    param:  i32,
) = "webgl_bridge_tex_parameteri";
extern fn native_generate_mipmap(handle: u32, target: u32) = "webgl_bridge_generate_mipmap";

extern fn native_create_sampler(handle: u32) -> u32 = "webgl_bridge_create_sampler";
extern fn native_delete_sampler(handle: u32, id: u32) = "webgl_bridge_delete_sampler";
extern fn native_bind_sampler(handle: u32, unit: u32, id: u32) = "webgl_bridge_bind_sampler";

extern fn native_create_vertex_array(handle: u32) -> u32 = "webgl_bridge_create_vertex_array";
extern fn native_delete_vertex_array(handle: u32, id: u32) = "webgl_bridge_delete_vertex_array";
extern fn native_bind_vertex_array(handle: u32, id: u32) = "webgl_bridge_bind_vertex_array";
extern fn native_enable_vertex_attrib_array(
    handle: u32,
    index:  u32,
) = "webgl_bridge_enable_vertex_attrib_array";
extern fn native_disable_vertex_attrib_array(
    handle: u32,
    index:  u32,
) = "webgl_bridge_disable_vertex_attrib_array";
extern fn native_vertex_attrib_pointer(
    handle:     u32,
    index:      u32,
    size:       i32,
    data_type:  u32,
    normalized: i32,
    stride:     i32,
    offset:     u64,
) = "webgl_bridge_vertex_attrib_pointer";

extern fn native_create_framebuffer(handle: u32) -> u32 = "webgl_bridge_create_framebuffer";
extern fn native_delete_framebuffer(handle: u32, id: u32) = "webgl_bridge_delete_framebuffer";
extern fn native_bind_framebuffer(handle: u32, target: u32, id: u32) = "webgl_bridge_bind_framebuffer";
extern fn native_framebuffer_texture_2d(
    handle:     u32,
    target:     u32,
    attachment: u32,
    tex_target: u32,
    tex_id:     u32,
    level:      i32,
) = "webgl_bridge_framebuffer_texture_2d";
extern fn native_framebuffer_renderbuffer(
    handle:     u32,
    target:     u32,
    attachment: u32,
    rbo_target: u32,
    rbo_id:     u32,
) = "webgl_bridge_framebuffer_renderbuffer";
extern fn native_check_framebuffer_status(
    handle: u32,
    target: u32,
) -> u32 = "webgl_bridge_check_framebuffer_status";

extern fn native_create_renderbuffer(handle: u32) -> u32 = "webgl_bridge_create_renderbuffer";
extern fn native_delete_renderbuffer(handle: u32, id: u32) = "webgl_bridge_delete_renderbuffer";
extern fn native_bind_renderbuffer(
    handle: u32,
    target: u32,
    id:     u32,
) = "webgl_bridge_bind_renderbuffer";
extern fn native_renderbuffer_storage(
    handle:          u32,
    target:          u32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) = "webgl_bridge_renderbuffer_storage";

extern fn native_viewport(handle: u32, x: i32, y: i32, w: i32, h: i32) = "webgl_bridge_viewport";
extern fn native_scissor(handle: u32, x: i32, y: i32, w: i32, h: i32) = "webgl_bridge_scissor";
extern fn native_clear_color(handle: u32, r: f32, g: f32, b: f32, a: f32) = "webgl_bridge_clear_color";
extern fn native_clear_depth(handle: u32, depth: f32) = "webgl_bridge_clear_depth";
extern fn native_clear_stencil(handle: u32, s: i32) = "webgl_bridge_clear_stencil";
extern fn native_clear(handle: u32, mask: u32) = "webgl_bridge_clear";
extern fn native_enable(handle: u32, cap: u32) = "webgl_bridge_enable";
extern fn native_disable(handle: u32, cap: u32) = "webgl_bridge_disable";
extern fn native_blend_func(handle: u32, sfactor: u32, dfactor: u32) = "webgl_bridge_blend_func";
extern fn native_depth_func(handle: u32, func: u32) = "webgl_bridge_depth_func";
extern fn native_cull_face(handle: u32, mode: u32) = "webgl_bridge_cull_face";
extern fn native_front_face(handle: u32, mode: u32) = "webgl_bridge_front_face";

extern fn native_draw_arrays(handle: u32, mode: u32, first: i32, count: i32) = "webgl_bridge_draw_arrays";
extern fn native_draw_elements(
    handle:     u32,
    mode:       u32,
    count:      i32,
    index_type: u32,
    offset:     u64,
) = "webgl_bridge_draw_elements";
extern fn native_draw_arrays_instanced(
    handle:         u32,
    mode:           u32,
    first:          i32,
    count:          i32,
    instance_count: i32,
) = "webgl_bridge_draw_arrays_instanced";
extern fn native_draw_elements_instanced(
    handle:         u32,
    mode:           u32,
    count:          i32,
    index_type:     u32,
    offset:         u64,
    instance_count: i32,
) = "webgl_bridge_draw_elements_instanced";
extern fn native_read_pixels_rgba(
    handle: u32,
    x:      i32,
    y:      i32,
    width:  i32,
    height: i32,
    dst:    u8[:],
) -> i32 = "webgl_bridge_read_pixels_rgba";

// ---- Validation and enum classification helpers ----------------------------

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

fn is_valid_draw_mode(mode: u32) -> bool {
    return mode <= GL_TRIANGLE_FAN;
}

fn is_valid_fbo_target(target: u32) -> bool {
    return target == GL_FRAMEBUFFER || target == GL_DRAW_FRAMEBUFFER || target == GL_READ_FRAMEBUFFER;
}

fn is_valid_fbo_attachment(att: u32) -> bool {
    return (att >= GL_COLOR_ATTACHMENT0 && att <= GL_COLOR_ATTACHMENT7) ||
        att == GL_DEPTH_ATTACHMENT || att == GL_STENCIL_ATTACHMENT ||
        att == GL_DEPTH_STENCIL_ATTACHMENT;
}

fn is_valid_blend_factor(f: u32) -> bool {
    return f == GL_ZERO || f == GL_ONE ||
        (f >= GL_SRC_COLOR && f <= GL_SRC_ALPHA_SATURATE) ||
        (f >= GL_CONSTANT_COLOR && f <= GL_ONE_MINUS_CONSTANT_ALPHA);
}

fn is_valid_depth_func(f: u32) -> bool {
    return f >= GL_NEVER && f <= GL_ALWAYS;
}

fn is_valid_attrib_type(t: u32) -> bool {
    return t == GL_BYTE || t == GL_UNSIGNED_BYTE || t == GL_SHORT ||
        t == GL_UNSIGNED_SHORT || t == GL_FLOAT || t == GL_HALF_FLOAT ||
        t == GL_INT || t == GL_UNSIGNED_INT;
}

fn index_type_byte_size(t: u32) -> u64 {
    if t == GL_UNSIGNED_BYTE { return 1; }
    if t == GL_UNSIGNED_SHORT { return 2; }
    if t == GL_UNSIGNED_INT { return 4; }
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

    var comps: i64 = 0;
    if format == GL_ALPHA || format == GL_LUMINANCE || format == GL_RED ||
        format == GL_RED_INTEGER || format == GL_DEPTH_COMPONENT {
        comps = 1;
    } else if format == GL_LUMINANCE_ALPHA || format == GL_RG || format == GL_RG_INTEGER ||
        format == GL_DEPTH_STENCIL {
        comps = 2;
    } else if format == GL_RGB || format == GL_RGB_INTEGER {
        comps = 3;
    } else if format == GL_RGBA || format == GL_RGBA_INTEGER {
        comps = 4;
    }
    guard comps > 0 else { return 0; }

    var bpc: i64 = 0;
    if pixel_type == GL_UNSIGNED_BYTE || pixel_type == GL_BYTE {
        bpc = 1;
    } else if pixel_type == GL_UNSIGNED_SHORT || pixel_type == GL_SHORT ||
        pixel_type == GL_HALF_FLOAT {
        bpc = 2;
    } else if pixel_type == GL_UNSIGNED_INT || pixel_type == GL_INT || pixel_type == GL_FLOAT {
        bpc = 4;
    }
    return (comps * bpc) as u64;
}

fn rbo_bytes_per_pixel(internal_format: u32) -> u64 {
    if internal_format == GL_STENCIL_INDEX8 || internal_format == GL_R8 {
        return 1;
    }
    if internal_format == GL_RGBA4 || internal_format == GL_RGB5_A1 ||
        internal_format == GL_RGB565 || internal_format == GL_DEPTH_COMPONENT16 ||
        internal_format == GL_RG8 {
        return 2;
    }
    if internal_format == GL_RGB8 || internal_format == GL_DEPTH_COMPONENT24 {
        return 3;
    }
    if internal_format == GL_RGBA8 || internal_format == GL_SRGB8_ALPHA8 ||
        internal_format == GL_DEPTH_COMPONENT32F || internal_format == GL_DEPTH24_STENCIL8 ||
        internal_format == GL_RGB10_A2 {
        return 4;
    }
    if internal_format == GL_DEPTH32F_STENCIL8 || internal_format == GL_RGBA16F {
        return 8;
    }
    if internal_format == GL_RGBA32F {
        return 16;
    }
    return 0;
}

// ---- Handle lookup helpers -------------------------------------------------

fn lookup_buffer(ctx: WebGlContext&, handle: u32) -> i64, bool {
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

fn reset_context_fields(ctx: WebGlContext&) {
    ctx.initialized = false;
    ctx.native_handle = 0;
    ctx.active_backend = WebGlActiveBackend.None;
    ctx.width = 0;
    ctx.height = 0;
    ctx.vram_bytes = 0;
    ctx.framebuffer_bytes = 0;
    ctx.last_error = GL_NO_ERROR;
    ctx.live_buffers = 0;
    ctx.live_textures = 0;
    ctx.live_shaders = 0;
    ctx.live_programs = 0;
    ctx.live_vaos = 0;
    ctx.live_fbos = 0;
    ctx.live_rbos = 0;
    ctx.live_samplers = 0;
    ctx.viewport_x = 0;
    ctx.viewport_y = 0;
    ctx.viewport_w = 0;
    ctx.viewport_h = 0;
    ctx.scissor_x = 0;
    ctx.scissor_y = 0;
    ctx.scissor_w = 0;
    ctx.scissor_h = 0;
    ctx.clear_r = 0.0;
    ctx.clear_g = 0.0;
    ctx.clear_b = 0.0;
    ctx.clear_a = 0.0;
    ctx.clear_depth = 1.0;
    ctx.clear_stencil = 0;
    ctx.blend_enabled = false;
    ctx.depth_test_enabled = false;
    ctx.stencil_test_enabled = false;
    ctx.cull_face_enabled = false;
    ctx.scissor_test_enabled = false;
    ctx.dither_enabled = true;
    ctx.polygon_offset_fill_enabled = false;
    ctx.blend_src_rgb = GL_ONE;
    ctx.blend_dst_rgb = GL_ZERO;
    ctx.blend_src_alpha = GL_ONE;
    ctx.blend_dst_alpha = GL_ZERO;
    ctx.depth_func_mode = GL_LESS;
    ctx.cull_face_mode = GL_BACK;
    ctx.front_face_mode = GL_CCW;
    ctx.active_tex_unit = 0;
    ctx.bound_array_buffer = 0;
    ctx.bound_element_array_buffer = 0;
    ctx.bound_uniform_buffer = 0;
    ctx.bound_copy_read_buffer = 0;
    ctx.bound_copy_write_buffer = 0;
    ctx.bound_program = 0;
    ctx.bound_vao = 0;
    ctx.bound_draw_fbo = 0;
    ctx.bound_read_fbo = 0;
    ctx.bound_rbo = 0;
    ctx.default_vao_enabled_attribs = 0;
    for i in 32 {
        ctx.bound_tex_2d[i] = 0;
        ctx.bound_tex_cube[i] = 0;
        ctx.bound_tex_3d[i] = 0;
        ctx.bound_tex_2d_array[i] = 0;
        ctx.bound_samplers[i] = 0;
    }
    if ctx.buffers.len > 0 { ctx.buffers.clear(); }
    if ctx.textures.len > 0 { ctx.textures.clear(); }
    if ctx.shaders.len > 0 { ctx.shaders.clear(); }
    if ctx.programs.len > 0 { ctx.programs.clear(); }
    if ctx.vaos.len > 0 { ctx.vaos.clear(); }
    if ctx.fbos.len > 0 { ctx.fbos.clear(); }
    if ctx.rbos.len > 0 { ctx.rbos.clear(); }
    if ctx.samplers.len > 0 { ctx.samplers.clear(); }
}

// ---- Context Lifecycle -----------------------------------------------------

// Probes whether ANGLE (`libEGL` + `libGLESv2`) can be dynamically loaded.
fn webgl_probe_angle(lib_dir: const u8[:] = "") -> bool {
    return native_probe_angle(lib_dir) != 0;
}

// Initializes an offscreen WebGL 2.0 context with fail-closed limits.
fn webgl_create_context(
    ctx:     WebGlContext&,
    width:   u32,
    height:  u32,
    backend: WebGlBackend = WebGlBackend.AutoAngle,
    limits:  WebGlLimits  = WebGlLimits { .. },
    lib_dir: const u8[:]  = "",
) -> WebGlError {
    guard !ctx.initialized else { return WebGlError.InvalidArg; }
    guard width > 0 && height > 0 else { return WebGlError.InvalidArg; }
    guard width <= limits.max_viewport_width && height <= limits.max_viewport_height else {
        return WebGlError.LimitExceeded;
    }

    let fb_bytes = (width as u64) * height * 4;
    guard fb_bytes <= limits.max_vram_bytes else { return WebGlError.LimitExceeded; }

    reset_context_fields(ctx);
    let req_code: i32 = match backend {
        AutoAngle => 0,
        SoftwareNull => 1,
    };
    var active_code: i32 = 0;
    let nh = native_create_context(width, height, req_code, lib_dir, active_code);
    guard nh != 0 else { return WebGlError.ContextInitFailed; }

    ctx.initialized = true;
    ctx.native_handle = nh;
    ctx.requested_backend = backend;
    ctx.active_backend = if active_code == 1 {
        WebGlActiveBackend.AngleGles3
    } else if active_code == 2 {
        WebGlActiveBackend.AngleGles2
    } else {
        WebGlActiveBackend.SoftwareNull
    };
    ctx.limits = limits;
    ctx.width = width;
    ctx.height = height;
    ctx.framebuffer_bytes = fb_bytes;
    ctx.vram_bytes = fb_bytes;
    ctx.viewport_w = width as! i32;
    ctx.viewport_h = height as! i32;
    ctx.scissor_w = width as! i32;
    ctx.scissor_h = height as! i32;
    return WebGlError.Ok;
}

// Releases native resources and resets all context state for reuse.
fn webgl_destroy_context(ctx: WebGlContext&) {
    if ctx.native_handle != 0 {
        native_destroy_context(ctx.native_handle);
    }
    reset_context_fields(ctx);
}

// Resizes the offscreen drawing buffer while enforcing viewport and VRAM ceilings.
fn webgl_resize(ctx: WebGlContext&, width: u32, height: u32) -> WebGlError {
    guard ctx.initialized else { return WebGlError.NotInitialized; }
    guard width > 0 && height > 0 else { return WebGlError.InvalidArg; }
    guard width <= ctx.limits.max_viewport_width && height <= ctx.limits.max_viewport_height else {
        return WebGlError.LimitExceeded;
    }

    let new_fb_bytes = (width as u64) * height * 4;
    guard vram_can_replace(ctx, ctx.framebuffer_bytes, new_fb_bytes) else {
        return WebGlError.OutOfMemory;
    }
    guard native_resize(ctx.native_handle, width, height) != 0 else {
        return WebGlError.ContextInitFailed;
    }

    vram_apply_replace(ctx, ctx.framebuffer_bytes, new_fb_bytes);
    ctx.framebuffer_bytes = new_fb_bytes;
    ctx.width = width;
    ctx.height = height;
    ctx.viewport_x = 0;
    ctx.viewport_y = 0;
    ctx.viewport_w = width as! i32;
    ctx.viewport_h = height as! i32;
    ctx.scissor_x = 0;
    ctx.scissor_y = 0;
    ctx.scissor_w = width as! i32;
    ctx.scissor_h = height as! i32;
    return WebGlError.Ok;
}

// Binds the underlying ANGLE/EGL context on the calling thread.
fn webgl_make_current(ctx: WebGlContext&) -> WebGlError {
    guard ctx.initialized else { return WebGlError.NotInitialized; }
    guard native_make_current(ctx.native_handle) != 0 else { return WebGlError.ContextLost; }
    return WebGlError.Ok;
}

// Returns and clears the sticky GL error code (WebGL 1.0 §5.14.1).
fn get_error(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return GL_CONTEXT_LOST_WEBGL; }
    let err = ctx.last_error;
    ctx.last_error = GL_NO_ERROR;
    let native_err = native_get_error(ctx.native_handle);
    if err != GL_NO_ERROR {
        return err;
    }
    return native_err;
}

// ---- Buffers ---------------------------------------------------------------

fn create_buffer(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_buffers < ctx.limits.max_buffers &&
        ctx.live_buffers < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_buffer(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.buffers {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.target = 0;
            slot.usage = GL_STATIC_DRAW;
            slot.byte_len = 0;
            ctx.live_buffers += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.buffers.len;
    ctx.buffers.push(BufferSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_buffers += 1;
    return encode_handle(idx, 1);
}

fn delete_buffer(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_buffer(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.buffers[idx];
    if ctx.bound_array_buffer == handle { ctx.bound_array_buffer = 0; }
    if ctx.bound_element_array_buffer == handle { ctx.bound_element_array_buffer = 0; }
    if ctx.bound_uniform_buffer == handle { ctx.bound_uniform_buffer = 0; }
    if ctx.bound_copy_read_buffer == handle { ctx.bound_copy_read_buffer = 0; }
    if ctx.bound_copy_write_buffer == handle { ctx.bound_copy_write_buffer = 0; }
    for &v in ctx.vaos {
        if v.alive && v.element_array_buffer == handle {
            v.element_array_buffer = 0;
        }
    }
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_buffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.byte_len = 0;
    ctx.live_buffers -= 1;
}

fn bind_buffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_buffer_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_buffer(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        let slot .= ctx.buffers[idx];
        if slot.target == 0 {
            slot.target = target;
        }
        nid = slot.native_id;
    }
    if target == GL_ARRAY_BUFFER {
        ctx.bound_array_buffer = handle;
    } else if target == GL_ELEMENT_ARRAY_BUFFER {
        if ctx.bound_vao != WEBGL_HANDLE_NONE {
            let vidx, vok = lookup_vao(ctx, ctx.bound_vao);
            if vok { ctx.vaos[vidx].element_array_buffer = handle; }
        } else {
            ctx.bound_element_array_buffer = handle;
        }
    } else if target == GL_UNIFORM_BUFFER {
        ctx.bound_uniform_buffer = handle;
    } else if target == GL_COPY_READ_BUFFER {
        ctx.bound_copy_read_buffer = handle;
    } else if target == GL_COPY_WRITE_BUFFER {
        ctx.bound_copy_write_buffer = handle;
    }
    native_bind_buffer(ctx.native_handle, target, nid);
}

fn buffer_data(ctx: WebGlContext&, target: u32, data: const u8[:], usage: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_buffer_target(target) && is_valid_buffer_usage(usage) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let bh = bound_buffer_for_target(ctx, target);
    let idx, ok = lookup_buffer(ctx, bh);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let new_len = data.len as u64;
    let slot .= ctx.buffers[idx];
    guard vram_can_replace(ctx, slot.byte_len, new_len) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    vram_apply_replace(ctx, slot.byte_len, new_len);
    slot.byte_len = new_len;
    slot.usage = usage;
    native_buffer_data(ctx.native_handle, target, new_len, data, usage);
}

fn buffer_data_alloc(ctx: WebGlContext&, target: u32, byte_len: u64, usage: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_buffer_target(target) && is_valid_buffer_usage(usage) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let bh = bound_buffer_for_target(ctx, target);
    let idx, ok = lookup_buffer(ctx, bh);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.buffers[idx];
    guard vram_can_replace(ctx, slot.byte_len, byte_len) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    vram_apply_replace(ctx, slot.byte_len, byte_len);
    slot.byte_len = byte_len;
    slot.usage = usage;
    let empty: const u8[:] = "";
    native_buffer_data(ctx.native_handle, target, byte_len, empty, usage);
}

fn buffer_sub_data(ctx: WebGlContext&, target: u32, dst_offset: u64, data: const u8[:]) {
    guard ctx.initialized else { return; }
    guard is_valid_buffer_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let bh = bound_buffer_for_target(ctx, target);
    let idx, ok = lookup_buffer(ctx, bh);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.buffers[idx];
    let n = data.len as u64;
    guard dst_offset <= slot.byte_len && n <= slot.byte_len - dst_offset else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_buffer_sub_data(ctx.native_handle, target, dst_offset, data);
}

// ---- Shaders & Programs ----------------------------------------------------

fn create_shader(ctx: WebGlContext&, shader_type: u32) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard shader_type == GL_VERTEX_SHADER || shader_type == GL_FRAGMENT_SHADER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return WEBGL_HANDLE_NONE;
    }
    guard ctx.live_shaders < ctx.limits.max_shaders &&
        ctx.live_shaders < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_shader(ctx.native_handle, shader_type);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.shaders {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.shader_type = shader_type;
            slot.source_len = 0;
            slot.compiled = false;
            slot.compile_ok = false;
            slot.attached_count = 0;
            ctx.live_shaders += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.shaders.len;
    ctx.shaders.push(ShaderSlot {
        alive:       true,
        generation:  1,
        native_id:   nid,
        shader_type: shader_type,
        ..
    });
    ctx.live_shaders += 1;
    return encode_handle(idx, 1);
}

fn delete_shader(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.shaders[idx];
    native_delete_shader(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.source_len = 0;
    slot.compiled = false;
    slot.compile_ok = false;
    ctx.live_shaders -= 1;
}

fn shader_source(ctx: WebGlContext&, handle: u32, src: const u8[:]) {
    guard ctx.initialized else { return; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard (src.len as u64) <= ctx.limits.max_shader_source_bytes else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    let slot .= ctx.shaders[idx];
    slot.source_len = src.len as! u32;
    slot.compiled = false;
    slot.compile_ok = false;
    native_shader_source(ctx.native_handle, slot.native_id, src);
}

fn compile_shader(ctx: WebGlContext&, handle: u32) -> bool {
    guard ctx.initialized else { return false; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let slot .= ctx.shaders[idx];
    let res = native_compile_shader(ctx.native_handle, slot.native_id) != 0;
    slot.compiled = true;
    slot.compile_ok = res;
    return res;
}

fn get_shader_info_log(ctx: WebGlContext&, handle: u32, out: u8[>..]&) -> bool {
    if out.len > 0 { out.clear(); }
    guard ctx.initialized else { return false; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[512] = [0; 512];
    let n = native_get_shader_info_log(ctx.native_handle, ctx.shaders[idx].native_id, buf[..]);
    if n > 0 && n <= 512 {
        out.append(buf[0..n]);
    }
    return true;
}

fn create_program(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_programs < ctx.limits.max_programs &&
        ctx.live_programs < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_program(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.programs {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.vertex_shader = 0;
            slot.fragment_shader = 0;
            slot.linked = false;
            slot.link_ok = false;
            ctx.live_programs += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.programs.len;
    ctx.programs.push(ProgramSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_programs += 1;
    return encode_handle(idx, 1);
}

fn delete_program(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_program(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_program == handle {
        ctx.bound_program = 0;
        native_use_program(ctx.native_handle, 0);
    }
    let slot .= ctx.programs[idx];
    native_delete_program(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.vertex_shader = 0;
    slot.fragment_shader = 0;
    slot.linked = false;
    slot.link_ok = false;
    ctx.live_programs -= 1;
}

fn attach_shader(ctx: WebGlContext&, prog: u32, shader: u32) {
    guard ctx.initialized else { return; }
    let pidx, pok = lookup_program(ctx, prog);
    let sidx, sok = lookup_shader(ctx, shader);
    guard pok && sok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let p .= ctx.programs[pidx];
    let s .= ctx.shaders[sidx];
    if s.shader_type == GL_VERTEX_SHADER {
        guard p.vertex_shader == 0 else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        p.vertex_shader = shader;
    } else {
        guard p.fragment_shader == 0 else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        p.fragment_shader = shader;
    }
    s.attached_count += 1;
    native_attach_shader(ctx.native_handle, p.native_id, s.native_id);
}

fn link_program(ctx: WebGlContext&, prog: u32) -> bool {
    guard ctx.initialized else { return false; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let p .= ctx.programs[pidx];
    let res = native_link_program(ctx.native_handle, p.native_id) != 0;
    p.linked = true;
    p.link_ok = res;
    return res;
}

fn get_program_info_log(ctx: WebGlContext&, prog: u32, out: u8[>..]&) -> bool {
    if out.len > 0 { out.clear(); }
    guard ctx.initialized else { return false; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[512] = [0; 512];
    let n = native_get_program_info_log(ctx.native_handle, ctx.programs[pidx].native_id, buf[..]);
    if n > 0 && n <= 512 {
        out.append(buf[0..n]);
    }
    return true;
}

fn use_program(ctx: WebGlContext&, prog: u32) {
    guard ctx.initialized else { return; }
    if prog == WEBGL_HANDLE_NONE {
        ctx.bound_program = 0;
        native_use_program(ctx.native_handle, 0);
        return;
    }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.bound_program = prog;
    native_use_program(ctx.native_handle, ctx.programs[pidx].native_id);
}

fn get_attrib_location(ctx: WebGlContext&, prog: u32, name: const u8[:]) -> i32 {
    guard ctx.initialized else { return -1; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return -1;
    }
    guard name.len > 0 else { return -1; }
    return native_get_attrib_location(ctx.native_handle, ctx.programs[pidx].native_id, name);
}

fn get_uniform_location(ctx: WebGlContext&, prog: u32, name: const u8[:]) -> i32 {
    guard ctx.initialized else { return -1; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return -1;
    }
    guard name.len > 0 else { return -1; }
    return native_get_uniform_location(ctx.native_handle, ctx.programs[pidx].native_id, name);
}

fn uniform1i(ctx: WebGlContext&, loc: i32, v0: i32) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform1i(ctx.native_handle, loc, v0);
}

fn uniform1f(ctx: WebGlContext&, loc: i32, v0: f32) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform1f(ctx.native_handle, loc, v0);
}

fn uniform2f(ctx: WebGlContext&, loc: i32, v0: f32, v1: f32) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform2f(ctx.native_handle, loc, v0, v1);
}

fn uniform3f(ctx: WebGlContext&, loc: i32, v0: f32, v1: f32, v2: f32) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform3f(ctx.native_handle, loc, v0, v1, v2);
}

fn uniform4f(ctx: WebGlContext&, loc: i32, v0: f32, v1: f32, v2: f32, v3: f32) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform4f(ctx.native_handle, loc, v0, v1, v2, v3);
}

fn uniform_matrix4fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    guard ctx.initialized else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard value.len >= 16 && (value.len % 16) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if loc == -1 { return; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_uniform_matrix4fv(ctx.native_handle, loc, if transpose { 1 } else { 0 }, value);
}

// ---- Textures & Samplers ---------------------------------------------------

fn create_texture(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_textures < ctx.limits.max_textures &&
        ctx.live_textures < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_texture(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.textures {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.target = 0;
            slot.width = 0;
            slot.height = 0;
            slot.internal_format = GL_RGBA;
            slot.byte_len = 0;
            slot.has_mipmaps = false;
            ctx.live_textures += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.textures.len;
    ctx.textures.push(TextureSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_textures += 1;
    return encode_handle(idx, 1);
}

fn delete_texture(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_texture(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 32 {
        if ctx.bound_tex_2d[i] == handle { ctx.bound_tex_2d[i] = 0; }
        if ctx.bound_tex_cube[i] == handle { ctx.bound_tex_cube[i] = 0; }
        if ctx.bound_tex_3d[i] == handle { ctx.bound_tex_3d[i] = 0; }
        if ctx.bound_tex_2d_array[i] == handle { ctx.bound_tex_2d_array[i] = 0; }
    }
    let slot .= ctx.textures[idx];
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_texture(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.byte_len = 0;
    ctx.live_textures -= 1;
}

fn active_texture(ctx: WebGlContext&, unit: u32) {
    guard ctx.initialized else { return; }
    guard unit >= GL_TEXTURE0 && unit < GL_TEXTURE0 + WEBGL_MAX_TEX_UNITS else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.active_tex_unit = unit - GL_TEXTURE0;
    native_active_texture(ctx.native_handle, unit);
}

fn bind_texture(ctx: WebGlContext&, target: u32, handle: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_texture_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_texture(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        let slot .= ctx.textures[idx];
        if slot.target == 0 {
            slot.target = target;
        } else if slot.target != target {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        nid = slot.native_id;
    }
    let u = ctx.active_tex_unit as i64;
    if target == GL_TEXTURE_2D {
        ctx.bound_tex_2d[u] = handle;
    } else if target == GL_TEXTURE_CUBE_MAP {
        ctx.bound_tex_cube[u] = handle;
    } else if target == GL_TEXTURE_3D {
        ctx.bound_tex_3d[u] = handle;
    } else if target == GL_TEXTURE_2D_ARRAY {
        ctx.bound_tex_2d_array[u] = handle;
    }
    native_bind_texture(ctx.native_handle, target, nid);
}

fn tex_image_2d(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pixels:          const u8[:],
) {
    guard ctx.initialized else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && border == 0 && width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }

    let req_bytes = (width as u64) * (height as u64) * bpp;
    if pixels.len > 0 {
        guard (pixels.len as u64) >= req_bytes else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
    }
    let slot .= ctx.textures[idx];
    let old_bytes = if level == 0 { slot.byte_len } else { 0 };
    guard vram_can_replace(ctx, old_bytes, req_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    if level == 0 {
        vram_apply_replace(ctx, slot.byte_len, req_bytes);
        slot.width = width as! u32;
        slot.height = height as! u32;
        slot.internal_format = internal_format;
        slot.byte_len = req_bytes;
    } else {
        vram_apply_replace(ctx, 0, req_bytes);
        slot.byte_len += req_bytes;
    }
    native_tex_image_2d(
        ctx.native_handle,
        target,
        level,
        internal_format,
        width,
        height,
        border,
        format,
        pixel_type,
        pixels,
    );
}

fn tex_sub_image_2d(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pixels:     const u8[:],
) {
    guard ctx.initialized else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && xoffset >= 0 && yoffset >= 0 && width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    if level == 0 {
        let xend = (xoffset as u64) + (width as u64);
        let yend = (yoffset as u64) + (height as u64);
        guard xend <= slot.width && yend <= slot.height else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let req_bytes = (width as u64) * (height as u64) * bpp;
    guard (pixels.len as u64) >= req_bytes else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_tex_sub_image_2d(
        ctx.native_handle,
        target,
        level,
        xoffset,
        yoffset,
        width,
        height,
        format,
        pixel_type,
        pixels,
    );
}

fn tex_parameteri(ctx: WebGlContext&, target: u32, pname: u32, param: i32) {
    guard ctx.initialized else { return; }
    guard is_valid_texture_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    if pname == GL_TEXTURE_MIN_FILTER {
        slot.min_filter = param as! u32;
    } else if pname == GL_TEXTURE_MAG_FILTER {
        slot.mag_filter = param as! u32;
    } else if pname == GL_TEXTURE_WRAP_S {
        slot.wrap_s = param as! u32;
    } else if pname == GL_TEXTURE_WRAP_T {
        slot.wrap_t = param as! u32;
    }
    native_tex_parameteri(ctx.native_handle, target, pname, param);
}

fn generate_mipmap(ctx: WebGlContext&, target: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_texture_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.textures[idx].has_mipmaps = true;
    native_generate_mipmap(ctx.native_handle, target);
}

fn create_sampler(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_samplers < ctx.limits.max_samplers &&
        ctx.live_samplers < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_sampler(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    for &slot, i in ctx.samplers {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            ctx.live_samplers += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.samplers.len;
    ctx.samplers.push(SamplerSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_samplers += 1;
    return encode_handle(idx, 1);
}

fn delete_sampler(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_sampler(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 32 {
        if ctx.bound_samplers[i] == handle { ctx.bound_samplers[i] = 0; }
    }
    let slot .= ctx.samplers[idx];
    native_delete_sampler(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    ctx.live_samplers -= 1;
}

fn bind_sampler(ctx: WebGlContext&, unit: u32, handle: u32) {
    guard ctx.initialized else { return; }
    guard unit < WEBGL_MAX_TEX_UNITS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_sampler(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        nid = ctx.samplers[idx].native_id;
    }
    ctx.bound_samplers[unit as i64] = handle;
    native_bind_sampler(ctx.native_handle, unit, nid);
}

// ---- VAOs & Vertex Attributes ----------------------------------------------

fn create_vertex_array(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_vaos < ctx.limits.max_vaos &&
        ctx.live_vaos < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_vertex_array(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.vaos {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.element_array_buffer = 0;
            slot.enabled_attrib_mask = 0;
            ctx.live_vaos += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.vaos.len;
    ctx.vaos.push(VaoSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_vaos += 1;
    return encode_handle(idx, 1);
}

fn delete_vertex_array(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_vao(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_vao == handle {
        ctx.bound_vao = 0;
        native_bind_vertex_array(ctx.native_handle, 0);
    }
    let slot .= ctx.vaos[idx];
    native_delete_vertex_array(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.element_array_buffer = 0;
    slot.enabled_attrib_mask = 0;
    ctx.live_vaos -= 1;
}

fn bind_vertex_array(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized else { return; }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_vao(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        nid = ctx.vaos[idx].native_id;
    }
    ctx.bound_vao = handle;
    native_bind_vertex_array(ctx.native_handle, nid);
}

fn enable_vertex_attrib_array(ctx: WebGlContext&, index: u32) {
    guard ctx.initialized else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bit: u32 = 1 << index;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok { ctx.vaos[vidx].enabled_attrib_mask |= bit; }
    } else {
        ctx.default_vao_enabled_attribs |= bit;
    }
    native_enable_vertex_attrib_array(ctx.native_handle, index);
}

fn disable_vertex_attrib_array(ctx: WebGlContext&, index: u32) {
    guard ctx.initialized else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let mask: u32 = ~(1 << index);
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok { ctx.vaos[vidx].enabled_attrib_mask &= mask; }
    } else {
        ctx.default_vao_enabled_attribs &= mask;
    }
    native_disable_vertex_attrib_array(ctx.native_handle, index);
}

fn vertex_attrib_pointer(
    ctx:        WebGlContext&,
    index:      u32,
    size:       i32,
    data_type:  u32,
    normalized: bool,
    stride:     i32,
    offset:     u64,
) {
    guard ctx.initialized else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard size >= 1 && size <= 4 && stride >= 0 && stride <= 255 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard is_valid_attrib_type(data_type) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard ctx.bound_array_buffer != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_vertex_attrib_pointer(
        ctx.native_handle,
        index,
        size,
        data_type,
        if normalized { 1 } else { 0 },
        stride,
        offset,
    );
}

// ---- Framebuffers & Renderbuffers ------------------------------------------

fn create_framebuffer(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_fbos < ctx.limits.max_fbos &&
        ctx.live_fbos < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_framebuffer(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.fbos {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.color_tex = 0;
            slot.depth_rbo = 0;
            slot.stencil_rbo = 0;
            slot.depth_stencil_rbo = 0;
            slot.status = GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT;
            ctx.live_fbos += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.fbos.len;
    ctx.fbos.push(FboSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_fbos += 1;
    return encode_handle(idx, 1);
}

fn delete_framebuffer(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_fbo(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_draw_fbo == handle {
        ctx.bound_draw_fbo = 0;
        native_bind_framebuffer(ctx.native_handle, GL_DRAW_FRAMEBUFFER, 0);
    }
    if ctx.bound_read_fbo == handle {
        ctx.bound_read_fbo = 0;
        native_bind_framebuffer(ctx.native_handle, GL_READ_FRAMEBUFFER, 0);
    }
    let slot .= ctx.fbos[idx];
    native_delete_framebuffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    ctx.live_fbos -= 1;
}

fn bind_framebuffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_fbo_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_fbo(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        nid = ctx.fbos[idx].native_id;
    }
    if target == GL_FRAMEBUFFER {
        ctx.bound_draw_fbo = handle;
        ctx.bound_read_fbo = handle;
    } else if target == GL_DRAW_FRAMEBUFFER {
        ctx.bound_draw_fbo = handle;
    } else if target == GL_READ_FRAMEBUFFER {
        ctx.bound_read_fbo = handle;
    }
    native_bind_framebuffer(ctx.native_handle, target, nid);
}

fn framebuffer_texture_2d(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    tex_target: u32,
    texture:    u32,
    level:      i32,
) {
    guard ctx.initialized else { return; }
    guard is_valid_fbo_target(target) && is_valid_fbo_attachment(attachment) &&
        is_valid_tex_image_2d_target(tex_target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let fbo_handle = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    let fidx, fok = lookup_fbo(ctx, fbo_handle);
    guard fok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var tex_nid: u32 = 0;
    if texture != WEBGL_HANDLE_NONE {
        let tidx, tok = lookup_texture(ctx, texture);
        guard tok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        tex_nid = ctx.textures[tidx].native_id;
    }
    if attachment == GL_COLOR_ATTACHMENT0 {
        ctx.fbos[fidx].color_tex = texture;
    }
    native_framebuffer_texture_2d(ctx.native_handle, target, attachment, tex_target, tex_nid, level);
}

fn framebuffer_renderbuffer(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    rbo_target: u32,
    rbo:        u32,
) {
    guard ctx.initialized else { return; }
    guard is_valid_fbo_target(target) && is_valid_fbo_attachment(attachment) &&
        rbo_target == GL_RENDERBUFFER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let fbo_handle = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    let fidx, fok = lookup_fbo(ctx, fbo_handle);
    guard fok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var rbo_nid: u32 = 0;
    if rbo != WEBGL_HANDLE_NONE {
        let ridx, rok = lookup_rbo(ctx, rbo);
        guard rok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        rbo_nid = ctx.rbos[ridx].native_id;
    }
    if attachment == GL_DEPTH_ATTACHMENT {
        ctx.fbos[fidx].depth_rbo = rbo;
    } else if attachment == GL_STENCIL_ATTACHMENT {
        ctx.fbos[fidx].stencil_rbo = rbo;
    } else if attachment == GL_DEPTH_STENCIL_ATTACHMENT {
        ctx.fbos[fidx].depth_stencil_rbo = rbo;
    }
    native_framebuffer_renderbuffer(ctx.native_handle, target, attachment, rbo_target, rbo_nid);
}

fn check_framebuffer_status(ctx: WebGlContext&, target: u32) -> u32 {
    guard ctx.initialized else { return 0; }
    guard is_valid_fbo_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let status = native_check_framebuffer_status(ctx.native_handle, target);
    let fbo_handle = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    if fbo_handle != WEBGL_HANDLE_NONE {
        let fidx, ok = lookup_fbo(ctx, fbo_handle);
        if ok { ctx.fbos[fidx].status = status; }
    }
    return status;
}

fn create_renderbuffer(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_rbos < ctx.limits.max_rbos &&
        ctx.live_rbos < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_renderbuffer(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }

    for &slot, i in ctx.rbos {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.width = 0;
            slot.height = 0;
            slot.byte_len = 0;
            ctx.live_rbos += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.rbos.len;
    ctx.rbos.push(RboSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_rbos += 1;
    return encode_handle(idx, 1);
}

fn delete_renderbuffer(ctx: WebGlContext&, handle: u32) {
    guard ctx.initialized && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_rbo(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_rbo == handle {
        ctx.bound_rbo = 0;
        native_bind_renderbuffer(ctx.native_handle, GL_RENDERBUFFER, 0);
    }
    let slot .= ctx.rbos[idx];
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_renderbuffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.byte_len = 0;
    ctx.live_rbos -= 1;
}

fn bind_renderbuffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard ctx.initialized else { return; }
    guard target == GL_RENDERBUFFER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_rbo(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        nid = ctx.rbos[idx].native_id;
    }
    ctx.bound_rbo = handle;
    native_bind_renderbuffer(ctx.native_handle, target, nid);
}

fn renderbuffer_storage(
    ctx:             WebGlContext&,
    target:          u32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) {
    guard ctx.initialized else { return; }
    guard target == GL_RENDERBUFFER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard width >= 0 && height >= 0 && (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = rbo_bytes_per_pixel(internal_format);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_rbo(ctx, ctx.bound_rbo);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let req_bytes = (width as u64) * (height as u64) * bpp;
    let slot .= ctx.rbos[idx];
    guard vram_can_replace(ctx, slot.byte_len, req_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    vram_apply_replace(ctx, slot.byte_len, req_bytes);
    slot.internal_format = internal_format;
    slot.width = width as! u32;
    slot.height = height as! u32;
    slot.byte_len = req_bytes;
    native_renderbuffer_storage(ctx.native_handle, target, internal_format, width, height);
}

// ---- Viewport, Scissor, Clear, Pipeline State & Draw -----------------------

fn viewport(ctx: WebGlContext&, x: i32, y: i32, width: i32, height: i32) {
    guard ctx.initialized else { return; }
    guard width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    ctx.viewport_x = x;
    ctx.viewport_y = y;
    ctx.viewport_w = width;
    ctx.viewport_h = height;
    native_viewport(ctx.native_handle, x, y, width, height);
}

fn scissor(ctx: WebGlContext&, x: i32, y: i32, width: i32, height: i32) {
    guard ctx.initialized else { return; }
    guard width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    ctx.scissor_x = x;
    ctx.scissor_y = y;
    ctx.scissor_w = width;
    ctx.scissor_h = height;
    native_scissor(ctx.native_handle, x, y, width, height);
}

fn clear_color(ctx: WebGlContext&, r: f32, g: f32, b: f32, a: f32) {
    guard ctx.initialized else { return; }
    ctx.clear_r = r;
    ctx.clear_g = g;
    ctx.clear_b = b;
    ctx.clear_a = a;
    native_clear_color(ctx.native_handle, r, g, b, a);
}

fn clear_depth(ctx: WebGlContext&, depth: f32) {
    guard ctx.initialized else { return; }
    ctx.clear_depth = depth;
    native_clear_depth(ctx.native_handle, depth);
}

fn clear_stencil(ctx: WebGlContext&, s: i32) {
    guard ctx.initialized else { return; }
    ctx.clear_stencil = s;
    native_clear_stencil(ctx.native_handle, s);
}

fn clear(ctx: WebGlContext&, mask: u32) {
    guard ctx.initialized else { return; }
    let allowed = GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT | GL_STENCIL_BUFFER_BIT;
    guard (mask & ~allowed) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_clear(ctx.native_handle, mask);
}

fn set_cap_state(ctx: WebGlContext&, cap: u32, on: bool) -> bool {
    if cap == GL_BLEND {
        ctx.blend_enabled = on;
        return true;
    }
    if cap == GL_DEPTH_TEST {
        ctx.depth_test_enabled = on;
        return true;
    }
    if cap == GL_STENCIL_TEST {
        ctx.stencil_test_enabled = on;
        return true;
    }
    if cap == GL_CULL_FACE {
        ctx.cull_face_enabled = on;
        return true;
    }
    if cap == GL_SCISSOR_TEST {
        ctx.scissor_test_enabled = on;
        return true;
    }
    if cap == GL_DITHER {
        ctx.dither_enabled = on;
        return true;
    }
    if cap == GL_POLYGON_OFFSET_FILL {
        ctx.polygon_offset_fill_enabled = on;
        return true;
    }
    return cap == GL_SAMPLE_ALPHA_TO_COVERAGE || cap == GL_SAMPLE_COVERAGE ||
        cap == GL_RASTERIZER_DISCARD || cap == GL_PRIMITIVE_RESTART_FIXED_INDEX;
}

fn enable(ctx: WebGlContext&, cap: u32) {
    guard ctx.initialized else { return; }
    guard set_cap_state(ctx, cap, true) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_enable(ctx.native_handle, cap);
}

fn disable(ctx: WebGlContext&, cap: u32) {
    guard ctx.initialized else { return; }
    guard set_cap_state(ctx, cap, false) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_disable(ctx.native_handle, cap);
}

fn blend_func(ctx: WebGlContext&, sfactor: u32, dfactor: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_blend_factor(sfactor) && is_valid_blend_factor(dfactor) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.blend_src_rgb = sfactor;
    ctx.blend_dst_rgb = dfactor;
    ctx.blend_src_alpha = sfactor;
    ctx.blend_dst_alpha = dfactor;
    native_blend_func(ctx.native_handle, sfactor, dfactor);
}

fn depth_func(ctx: WebGlContext&, func: u32) {
    guard ctx.initialized else { return; }
    guard is_valid_depth_func(func) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.depth_func_mode = func;
    native_depth_func(ctx.native_handle, func);
}

fn cull_face(ctx: WebGlContext&, mode: u32) {
    guard ctx.initialized else { return; }
    guard mode == GL_FRONT || mode == GL_BACK || mode == GL_FRONT_AND_BACK else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.cull_face_mode = mode;
    native_cull_face(ctx.native_handle, mode);
}

fn front_face(ctx: WebGlContext&, mode: u32) {
    guard ctx.initialized else { return; }
    guard mode == GL_CW || mode == GL_CCW else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.front_face_mode = mode;
    native_front_face(ctx.native_handle, mode);
}

fn validate_draw_elements_bounds(
    ctx:        WebGlContext&,
    count:      i32,
    index_type: u32,
    offset:     u64,
) -> bool {
    let elem_sz = index_type_byte_size(index_type);
    guard elem_sz > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard (offset % elem_sz) == 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let ebo_h = current_element_array_buffer(ctx);
    let idx, ok = lookup_buffer(ctx, ebo_h);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let req = (count as u64) * elem_sz;
    let ebo_len = ctx.buffers[idx].byte_len;
    guard offset <= ebo_len && req <= ebo_len - offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn draw_arrays(ctx: WebGlContext&, mode: u32, first: i32, count: i32) {
    guard ctx.initialized else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard first >= 0 && count >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_draw_arrays(ctx.native_handle, mode, first, count);
}

fn draw_elements(ctx: WebGlContext&, mode: u32, count: i32, index_type: u32, offset: u64) {
    guard ctx.initialized else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard count >= 0 && (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard validate_draw_elements_bounds(ctx, count, index_type, offset) else { return; }
    native_draw_elements(ctx.native_handle, mode, count, index_type, offset);
}

fn draw_arrays_instanced(
    ctx:            WebGlContext&,
    mode:           u32,
    first:          i32,
    count:          i32,
    instance_count: i32,
) {
    guard ctx.initialized else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard first >= 0 && count >= 0 && instance_count >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_draw_arrays_instanced(ctx.native_handle, mode, first, count, instance_count);
}

fn draw_elements_instanced(
    ctx:            WebGlContext&,
    mode:           u32,
    count:          i32,
    index_type:     u32,
    offset:         u64,
    instance_count: i32,
) {
    guard ctx.initialized else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard count >= 0 && instance_count >= 0 && (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard validate_draw_elements_bounds(ctx, count, index_type, offset) else { return; }
    native_draw_elements_instanced(
        ctx.native_handle,
        mode,
        count,
        index_type,
        offset,
        instance_count,
    );
}

// Reads back an offscreen RGBA8 rectangle into `dst` (4 bytes/pixel) ready for
// compositing as an RGBA texture in `goose-raven` / `anser`.
fn webgl_read_pixels_rgba(
    ctx:    WebGlContext&,
    x:      i32,
    y:      i32,
    width:  i32,
    height: i32,
    dst:    u8[:],
) -> bool {
    guard ctx.initialized else { return false; }
    guard x >= 0 && y >= 0 && width > 0 && height > 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    let xend = (x as u64) + (width as u64);
    let yend = (y as u64) + (height as u64);
    guard xend <= ctx.width && yend <= ctx.height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    let req_bytes = (width as u64) * (height as u64) * 4;
    guard (dst.len as u64) >= req_bytes else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return native_read_pixels_rgba(ctx.native_handle, x, y, width, height, dst) != 0;
}
