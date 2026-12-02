// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 context lifecycle, resource handle management, strict slice
// bounds and VRAM ceiling enforcement, draw commands, and RGBA readback.
namespace webgl;

import .constants;
import .state;

// ---- C11 bridge extern declarations (shim/angle_bridge.c) ------------------

extern fn native_probe_angle(lib_dir: const u8[:]) -> i32 = "webgl_bridge_probe_angle";
extern fn native_create_context_ex(
    width:              u32,
    height:             u32,
    requested_backend:  i32,
    lib_dir:            const u8[:],
    attr_flags:         u32,
    platform:           i32,
    max_vram_bytes:     u64,
    out_active_backend: i32&,
) -> u32 = "webgl_bridge_create_context_ex";
extern fn native_destroy_context(handle: u32) = "webgl_bridge_destroy_context";
extern fn native_get_max_color_attachments(handle: u32) -> i32 = "webgl_bridge_get_max_color_attachments";
extern fn native_resize(handle: u32, width: u32, height: u32) -> i32 = "webgl_bridge_resize";
extern fn native_make_current(handle: u32) -> i32 = "webgl_bridge_make_current";
extern fn native_get_error(handle: u32) -> u32 = "webgl_bridge_get_error";
extern fn native_end_frame(handle: u32) = "webgl_bridge_end_frame";
extern fn native_set_unpack_flags(
    handle:            u32,
    flip_y:            i32,
    premultiply_alpha: i32,
) = "webgl_bridge_set_unpack_flags";
extern fn native_ebo_max_index(
    handle:            u32,
    native_ebo_id:     u32,
    count:             i32,
    index_type:        u32,
    offset:            u64,
    primitive_restart: i32,
    out_max_index:     u32&,
) -> i32 = "webgl_bridge_ebo_max_index";
extern fn native_program_sampler_units_mask(
    handle:  u32,
    prog_id: u32,
) -> u32 = "webgl_bridge_program_sampler_units_mask";
extern fn native_program_active_attribs_mask(
    handle:  u32,
    prog_id: u32,
) -> u32 = "webgl_bridge_program_active_attribs_mask";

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

// ---- Context reset helpers -------------------------------------------------

fn reset_pipeline_state(ctx: WebGlContext&) {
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
    ctx.sample_alpha_to_coverage_enabled = false;
    ctx.sample_coverage_enabled = false;
    ctx.rasterizer_discard_enabled = false;
    ctx.primitive_restart_fixed_index_enabled = false;
    ctx.color_mask_r = true;
    ctx.color_mask_g = true;
    ctx.color_mask_b = true;
    ctx.color_mask_a = true;
    ctx.depth_mask = true;
    ctx.stencil_mask_front = 0xFFFFFFFF;
    ctx.stencil_mask_back = 0xFFFFFFFF;
    ctx.blend_src_rgb = GL_ONE;
    ctx.blend_dst_rgb = GL_ZERO;
    ctx.blend_src_alpha = GL_ONE;
    ctx.blend_dst_alpha = GL_ZERO;
    ctx.blend_eq_rgb = GL_FUNC_ADD;
    ctx.blend_eq_alpha = GL_FUNC_ADD;
    ctx.blend_color_r = 0.0;
    ctx.blend_color_g = 0.0;
    ctx.blend_color_b = 0.0;
    ctx.blend_color_a = 0.0;
    ctx.depth_func_mode = GL_LESS;
    ctx.cull_face_mode = GL_BACK;
    ctx.front_face_mode = GL_CCW;
}

fn reset_stencil_and_pixel_store(ctx: WebGlContext&) {
    ctx.stencil_func_front = GL_ALWAYS;
    ctx.stencil_ref_front = 0;
    ctx.stencil_value_mask_front = 0xFFFFFFFF;
    ctx.stencil_func_back = GL_ALWAYS;
    ctx.stencil_ref_back = 0;
    ctx.stencil_value_mask_back = 0xFFFFFFFF;
    ctx.stencil_fail_front = GL_KEEP;
    ctx.stencil_zfail_front = GL_KEEP;
    ctx.stencil_zpass_front = GL_KEEP;
    ctx.stencil_fail_back = GL_KEEP;
    ctx.stencil_zfail_back = GL_KEEP;
    ctx.stencil_zpass_back = GL_KEEP;
    ctx.depth_near = 0.0;
    ctx.depth_far = 1.0;
    ctx.polygon_offset_factor = 0.0;
    ctx.polygon_offset_units = 0.0;
    ctx.line_width = 1.0;
    ctx.sample_coverage_value = 1.0;
    ctx.sample_coverage_invert = false;
    ctx.generate_mipmap_hint = GL_DONT_CARE;
    ctx.fragment_derivative_hint = GL_DONT_CARE;
    ctx.pack_alignment = 4;
    ctx.pack_row_length = 0;
    ctx.pack_skip_pixels = 0;
    ctx.pack_skip_rows = 0;
    ctx.unpack_alignment = 4;
    ctx.unpack_row_length = 0;
    ctx.unpack_skip_pixels = 0;
    ctx.unpack_skip_rows = 0;
    ctx.unpack_image_height = 0;
    ctx.unpack_skip_images = 0;
    ctx.unpack_flip_y = false;
    ctx.unpack_premultiply_alpha = false;
    ctx.unpack_colorspace_conversion = GL_BROWSER_DEFAULT_WEBGL;
    ctx.read_buffer_mode = GL_BACK;
    ctx.draw_buffers[0] = GL_BACK;
    for i in 1..16 {
        ctx.draw_buffers[i] = GL_NONE;
    }
}

fn reset_bindings_and_tables(ctx: WebGlContext&) {
    ctx.active_tex_unit = 0;
    ctx.bound_array_buffer = 0;
    ctx.bound_element_array_buffer = 0;
    ctx.bound_uniform_buffer = 0;
    ctx.bound_copy_read_buffer = 0;
    ctx.bound_copy_write_buffer = 0;
    ctx.bound_pixel_pack_buffer = 0;
    ctx.bound_pixel_unpack_buffer = 0;
    ctx.bound_transform_feedback_buffer = 0;
    ctx.bound_program = 0;
    ctx.bound_vao = 0;
    ctx.bound_draw_fbo = 0;
    ctx.bound_read_fbo = 0;
    ctx.bound_rbo = 0;
    ctx.bound_tfb = 0;
    ctx.default_tfb_active = false;
    ctx.default_tfb_paused = false;
    ctx.default_tfb_primitive_mode = 0;
    ctx.active_query_any_samples = 0;
    ctx.active_query_any_samples_conservative = 0;
    ctx.active_query_tf_primitives = 0;
    ctx.active_query_time_elapsed = 0;
    ctx.default_vao_enabled_attribs = 0;
    for i in 16 {
        ctx.default_vao_attribs[i] = VertexAttribState { .. };
        let b = i * 4;
        ctx.current_vertex_attrib_f[b + 0] = 0.0;
        ctx.current_vertex_attrib_f[b + 1] = 0.0;
        ctx.current_vertex_attrib_f[b + 2] = 0.0;
        ctx.current_vertex_attrib_f[b + 3] = 1.0;
        ctx.current_vertex_attrib_i[b + 0] = 0;
        ctx.current_vertex_attrib_i[b + 1] = 0;
        ctx.current_vertex_attrib_i[b + 2] = 0;
        ctx.current_vertex_attrib_i[b + 3] = 1;
        ctx.current_vertex_attrib_u[b + 0] = 0;
        ctx.current_vertex_attrib_u[b + 1] = 0;
        ctx.current_vertex_attrib_u[b + 2] = 0;
        ctx.current_vertex_attrib_u[b + 3] = 1;
    }
    for i in 32 {
        ctx.indexed_ubo_buffers[i] = 0;
        ctx.indexed_ubo_offsets[i] = 0;
        ctx.indexed_ubo_sizes[i] = 0;
        ctx.indexed_tfb_buffers[i] = 0;
        ctx.indexed_tfb_offsets[i] = 0;
        ctx.indexed_tfb_sizes[i] = 0;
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
    if ctx.queries.len > 0 { ctx.queries.clear(); }
    if ctx.syncs.len > 0 { ctx.syncs.clear(); }
    if ctx.tfbs.len > 0 { ctx.tfbs.clear(); }
    if ctx.saved_lib_dir.len > 0 { ctx.saved_lib_dir.clear(); }
}

fn reset_extension_flags(ctx: WebGlContext&) {
    ctx.ext_anisotropic = false;
    ctx.ext_debug_renderer_info = false;
    ctx.ext_lose_context = false;
    ctx.ext_parallel_shader_compile = false;
    ctx.ext_multi_draw = false;
    ctx.ext_disjoint_timer_query = false;
    ctx.ext_color_buffer_float = false;
    ctx.ext_color_buffer_half_float = false;
    ctx.ext_texture_float_linear = false;
    ctx.ext_oes_vao = false;
    ctx.ext_standard_derivatives = false;
    ctx.ext_instanced_arrays = false;
    ctx.ext_oes_texture_half_float = false;
    ctx.ext_oes_texture_float = false;
    ctx.ext_webgl_color_buffer_float = false;
    ctx.ext_float_blend = false;
}

fn reset_context_fields(ctx: WebGlContext&) {
    ctx.initialized = false;
    ctx.context_lost = false;
    ctx.context_lost_error_pending = false;
    ctx.native_handle = 0;
    ctx.webgl_version = 2;
    ctx.last_query_ok = true;
    ctx.defer_async_queries = false;
    ctx.event_loop_epoch = 1;
    ctx.max_color_attachments = 8;
    ctx.requested_platform = WebGlAnglePlatform.Auto;
    ctx.active_backend = WebGlActiveBackend.None;
    ctx.attrs = WebGlContextAttributes { .. };
    ctx.width = 0;
    ctx.height = 0;
    ctx.vram_bytes = 0;
    ctx.framebuffer_bytes = 0;
    ctx.last_error = GL_NO_ERROR;
    reset_extension_flags(ctx);
    ctx.live_buffers = 0;
    ctx.live_textures = 0;
    ctx.live_shaders = 0;
    ctx.live_programs = 0;
    ctx.live_vaos = 0;
    ctx.live_fbos = 0;
    ctx.live_rbos = 0;
    ctx.live_samplers = 0;
    ctx.live_queries = 0;
    ctx.live_syncs = 0;
    ctx.live_tfbs = 0;
    reset_pipeline_state(ctx);
    reset_stencil_and_pixel_store(ctx);
    reset_bindings_and_tables(ctx);
}

// ---- Context Lifecycle -----------------------------------------------------

// Probes whether ANGLE (`libEGL` + `libGLESv2`) can be dynamically loaded.
fn webgl_probe_angle(lib_dir: const u8[:] = "") -> bool {
    return native_probe_angle(lib_dir) != 0;
}

fn pack_context_attr_flags(attrs: WebGlContextAttributes, webgl_version: u32) -> u32 {
    var flags: u32 = 0;
    if attrs.alpha { flags |= 1; }
    if attrs.depth { flags |= 2; }
    if attrs.stencil { flags |= 4; }
    if attrs.antialias { flags |= 8; }
    if attrs.premultiplied_alpha { flags |= 16; }
    if attrs.preserve_drawing_buffer { flags |= 32; }
    if webgl_version == 1 { flags |= 64; }
    return flags;
}

fn encode_angle_platform(p: WebGlAnglePlatform) -> i32 {
    match p {
        Auto => { return 0; },
        D3D11 => { return 1; },
        Vulkan => { return 2; },
        Metal => { return 3; },
        OpenGL => { return 4; },
        SwiftShader => { return 5; },
    }
}

// Initializes an offscreen WebGL 1.0 or 2.0 context with fail-closed limits.
fn webgl_create_context(
    ctx:           WebGlContext&,
    width:         u32,
    height:        u32,
    backend:       WebGlBackend           = WebGlBackend.AutoAngle,
    limits:        WebGlLimits            = WebGlLimits { .. },
    lib_dir:       const u8[:]            = "",
    attrs:         WebGlContextAttributes = WebGlContextAttributes { .. },
    platform:      WebGlAnglePlatform     = WebGlAnglePlatform.Auto,
    webgl_version: u32                    = 2,
) -> WebGlError {
    guard !ctx.initialized else { return WebGlError.InvalidArg; }
    guard width > 0 && height > 0 else { return WebGlError.InvalidArg; }
    guard width <= limits.max_viewport_width && height <= limits.max_viewport_height else {
        return WebGlError.LimitExceeded;
    }

    let fb_bytes = (width as u64) * height * 4;
    guard fb_bytes <= limits.max_vram_bytes else { return WebGlError.LimitExceeded; }

    reset_context_fields(ctx);
    let eff_ver: u32 = if webgl_version == 1 { 1 } else { 2 };
    let req_code: i32 = match backend {
        AutoAngle => 0,
        SoftwareNull => 1,
    };
    let attr_flags = pack_context_attr_flags(attrs, eff_ver);
    let plat_code = encode_angle_platform(platform);
    var active_code: i32 = 0;
    let nh = native_create_context_ex(
        width,
        height,
        req_code,
        lib_dir,
        attr_flags,
        plat_code,
        limits.max_vram_bytes,
        active_code,
    );
    guard nh != 0 else { return WebGlError.ContextInitFailed; }

    ctx.initialized = true;
    ctx.native_handle = nh;
    ctx.webgl_version = eff_ver;
    ctx.requested_backend = backend;
    ctx.requested_platform = platform;
    ctx.active_backend = if active_code == 1 {
        WebGlActiveBackend.AngleGles3
    } else if active_code == 2 {
        WebGlActiveBackend.AngleGles2
    } else {
        WebGlActiveBackend.SoftwareNull
    };
    let max_ca = native_get_max_color_attachments(nh);
    ctx.max_color_attachments = if max_ca > 0 && max_ca <= 16 { max_ca as! u32 } else { 1 };
    ctx.limits = limits;
    ctx.attrs = attrs;
    if lib_dir.len > 0 {
        ctx.saved_lib_dir.append(lib_dir);
    }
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
    guard !ctx.context_lost else { return WebGlError.ContextLost; }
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
    guard !ctx.context_lost else { return WebGlError.ContextLost; }
    guard native_make_current(ctx.native_handle) != 0 else {
        ctx.context_lost = true;
        ctx.context_lost_error_pending = true;
        return WebGlError.ContextLost;
    }
    return WebGlError.Ok;
}

// Completes a frame; clears the default drawing buffer when preserve_drawing_buffer is false.
fn webgl_end_frame(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    if ctx.attrs.preserve_drawing_buffer {
        return;
    }
    native_end_frame(ctx.native_handle);
}

// Advances the WebGL 2.0 event-loop epoch so pending queries/syncs can become available.
fn webgl_tick_event_loop(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    ctx.event_loop_epoch += 1;
}

// Returns and clears the sticky GL error code (WebGL 1.0 §5.14.1).
fn get_error(ctx: WebGlContext&) -> u32 {
    guard ctx.initialized else { return GL_CONTEXT_LOST_WEBGL; }
    if ctx.context_lost {
        if ctx.context_lost_error_pending {
            ctx.context_lost_error_pending = false;
            return GL_CONTEXT_LOST_WEBGL;
        }
        return GL_NO_ERROR;
    }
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
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.ever_bound = false;
            slot.ever_bound_element = false;
            slot.ever_bound_other = false;
            slot.delete_pending = false;
            ctx.live_buffers += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.buffers.len;
    ctx.buffers.push(BufferSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_buffers += 1;
    return encode_handle(idx, 1);
}

fn unbind_buffer_targets(ctx: WebGlContext&, handle: u32) {
    if ctx.bound_array_buffer == handle { ctx.bound_array_buffer = 0; }
    if ctx.bound_uniform_buffer == handle { ctx.bound_uniform_buffer = 0; }
    if ctx.bound_copy_read_buffer == handle { ctx.bound_copy_read_buffer = 0; }
    if ctx.bound_copy_write_buffer == handle { ctx.bound_copy_write_buffer = 0; }
    if ctx.bound_pixel_pack_buffer == handle { ctx.bound_pixel_pack_buffer = 0; }
    if ctx.bound_pixel_unpack_buffer == handle { ctx.bound_pixel_unpack_buffer = 0; }
    if ctx.bound_transform_feedback_buffer == handle { ctx.bound_transform_feedback_buffer = 0; }
}

fn unbind_buffer_from_current_vao(ctx: WebGlContext&, handle: u32) {
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, vok = lookup_vao(ctx, ctx.bound_vao);
        guard vok else { return; }
        let v .= ctx.vaos[vidx];
        if v.element_array_buffer == handle { v.element_array_buffer = 0; }
        for i in 16 {
            if v.attribs[i].buffer == handle { v.attribs[i].buffer = 0; }
        }
        return;
    }
    if ctx.bound_element_array_buffer == handle { ctx.bound_element_array_buffer = 0; }
    for i in 16 {
        if ctx.default_vao_attribs[i].buffer == handle { ctx.default_vao_attribs[i].buffer = 0; }
    }
}

fn unbind_buffer_from_current_tfb(ctx: WebGlContext&, handle: u32) {
    if ctx.bound_tfb != WEBGL_HANDLE_NONE {
        let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
        guard tok else { return; }
        let tf .= ctx.tfbs[tidx];
        for i in 32 {
            if tf.buffers[i] == handle {
                tf.buffers[i] = 0;
                tf.buffer_offsets[i] = 0;
                tf.buffer_sizes[i] = 0;
            }
        }
        return;
    }
    for i in 32 {
        if ctx.indexed_tfb_buffers[i] == handle {
            ctx.indexed_tfb_buffers[i] = 0;
            ctx.indexed_tfb_offsets[i] = 0;
            ctx.indexed_tfb_sizes[i] = 0;
        }
    }
}

fn unbind_buffer_current_vao_and_tfb(ctx: WebGlContext&, handle: u32) {
    for i in 32 {
        if ctx.indexed_ubo_buffers[i] == handle {
            ctx.indexed_ubo_buffers[i] = 0;
            ctx.indexed_ubo_offsets[i] = 0;
            ctx.indexed_ubo_sizes[i] = 0;
        }
    }
    unbind_buffer_from_current_vao(ctx, handle);
    unbind_buffer_from_current_tfb(ctx, handle);
}

fn buffer_referenced_by_vaos(ctx: WebGlContext&, handle: u32) -> bool {
    if ctx.bound_element_array_buffer == handle { return true; }
    for i in 16 {
        if ctx.default_vao_attribs[i].buffer == handle { return true; }
    }
    for &v in ctx.vaos {
        if !v.alive { continue; }
        if v.element_array_buffer == handle { return true; }
        for i in 16 {
            if v.attribs[i].buffer == handle { return true; }
        }
    }
    return false;
}

fn buffer_referenced_by_tfbs(ctx: WebGlContext&, handle: u32) -> bool {
    for i in 32 {
        if ctx.indexed_tfb_buffers[i] == handle { return true; }
    }
    for &tf in ctx.tfbs {
        if !tf.alive { continue; }
        for i in 32 {
            if tf.buffers[i] == handle { return true; }
        }
    }
    return false;
}

fn finalize_buffer_slot(ctx: WebGlContext&, idx: i64) {
    let slot .= ctx.buffers[idx];
    guard slot.alive else { return; }
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_buffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.byte_len = 0;
    slot.ever_bound = false;
    slot.ever_bound_element = false;
    slot.ever_bound_other = false;
    slot.delete_pending = false;
    ctx.live_buffers -= 1;
}

fn maybe_finalize_deleted_buffer(ctx: WebGlContext&, handle: u32) {
    if handle == WEBGL_HANDLE_NONE { return; }
    let idx, ok = lookup_buffer_retained(ctx, handle);
    guard ok && ctx.buffers[idx].delete_pending else { return; }
    if buffer_referenced_by_vaos(ctx, handle) || buffer_referenced_by_tfbs(ctx, handle) {
        return;
    }
    finalize_buffer_slot(ctx, idx);
}

fn delete_buffer(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_buffer(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.buffers.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    unbind_buffer_targets(ctx, handle);
    unbind_buffer_current_vao_and_tfb(ctx, handle);
    if buffer_referenced_by_vaos(ctx, handle) || buffer_referenced_by_tfbs(ctx, handle) {
        ctx.buffers[idx].delete_pending = true;
        return;
    }
    finalize_buffer_slot(ctx, idx);
}

fn assign_buffer_binding(ctx: WebGlContext&, target: u32, handle: u32) {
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
    } else if target == GL_PIXEL_PACK_BUFFER {
        ctx.bound_pixel_pack_buffer = handle;
    } else if target == GL_PIXEL_UNPACK_BUFFER {
        ctx.bound_pixel_unpack_buffer = handle;
    } else if target == GL_TRANSFORM_FEEDBACK_BUFFER {
        ctx.bound_transform_feedback_buffer = handle;
    }
}

fn bind_buffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_buffer_target_for_ctx(ctx, target) else {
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
        // WebGL 2.0 §5.1: ELEMENT_ARRAY_BUFFER may also bind to COPY_READ/COPY_WRITE,
        // while non-copy targets cannot mix with ELEMENT_ARRAY_BUFFER.
        if target == GL_ELEMENT_ARRAY_BUFFER {
            guard !slot.ever_bound_other else {
                record_gl_error(ctx, GL_INVALID_OPERATION);
                return;
            }
            slot.ever_bound_element = true;
        } else if target == GL_COPY_READ_BUFFER || target == GL_COPY_WRITE_BUFFER {
            if !slot.ever_bound_element {
                slot.ever_bound_other = true;
            }
        } else {
            guard !slot.ever_bound_element else {
                record_gl_error(ctx, GL_INVALID_OPERATION);
                return;
            }
            slot.ever_bound_other = true;
        }
        slot.ever_bound = true;
        if slot.target == 0 {
            slot.target = target;
        }
        nid = slot.native_id;
    }
    let prev_ebo = if target == GL_ELEMENT_ARRAY_BUFFER {
        current_element_array_buffer(ctx)
    } else {
        WEBGL_HANDLE_NONE
    };
    assign_buffer_binding(ctx, target, handle);
    native_bind_buffer(ctx.native_handle, target, nid);
    if prev_ebo != WEBGL_HANDLE_NONE && prev_ebo != handle {
        maybe_finalize_deleted_buffer(ctx, prev_ebo);
    }
}

fn buffer_data(ctx: WebGlContext&, target: u32, data: const u8[:], usage: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_buffer_target_for_ctx(ctx, target) && is_valid_buffer_usage(usage) else {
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
    guard context_ready(ctx) else { return; }
    guard is_valid_buffer_target_for_ctx(ctx, target) && is_valid_buffer_usage(usage) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard byte_len <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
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
    guard context_ready(ctx) else { return; }
    guard is_valid_buffer_target_for_ctx(ctx, target) else {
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
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.delete_pending = false;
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

fn finalize_shader_slot(ctx: WebGlContext&, idx: i64) {
    let slot .= ctx.shaders[idx];
    guard slot.alive else { return; }
    native_delete_shader(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.source_len = 0;
    slot.compiled = false;
    slot.compile_ok = false;
    slot.attached_count = 0;
    slot.delete_pending = false;
    ctx.live_shaders -= 1;
}

fn delete_shader(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.shaders.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    let slot .= ctx.shaders[idx];
    if slot.delete_pending { return; }
    if slot.attached_count > 0 {
        slot.delete_pending = true;
        return;
    }
    finalize_shader_slot(ctx, idx);
}

fn shader_source(ctx: WebGlContext&, handle: u32, src: const u8[:]) {
    guard context_ready(ctx) else { return; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(handle, ctx.shaders.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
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
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(handle, ctx.shaders.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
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
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_shader(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[8192] = [0; 8192];
    let n = native_get_shader_info_log(ctx.native_handle, ctx.shaders[idx].native_id, buf[..]);
    if n > 0 && n <= 8192 {
        out.append(buf[0..n]);
    }
    return true;
}

fn create_program(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.validated = false;
            slot.validate_ok = false;
            slot.delete_pending = false;
            slot.tf_buffer_mode = GL_INTERLEAVED_ATTRIBS;
            slot.tf_varying_count = 0;
            ctx.live_programs += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.programs.len;
    ctx.programs.push(ProgramSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_programs += 1;
    return encode_handle(idx, 1);
}

fn release_program_shader_ref(ctx: WebGlContext&, shader: u32) {
    if shader == WEBGL_HANDLE_NONE { return; }
    let sidx, sok = lookup_shader(ctx, shader);
    guard sok else { return; }
    if ctx.shaders[sidx].attached_count > 0 {
        ctx.shaders[sidx].attached_count -= 1;
    }
    if ctx.shaders[sidx].attached_count == 0 && ctx.shaders[sidx].delete_pending {
        finalize_shader_slot(ctx, sidx);
    }
}

fn finalize_program_slot(ctx: WebGlContext&, idx: i64) {
    let slot .= ctx.programs[idx];
    guard slot.alive else { return; }
    let vs = slot.vertex_shader;
    let fs = slot.fragment_shader;
    native_delete_program(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.vertex_shader = 0;
    slot.fragment_shader = 0;
    slot.linked = false;
    slot.link_ok = false;
    slot.validated = false;
    slot.validate_ok = false;
    slot.delete_pending = false;
    ctx.live_programs -= 1;
    release_program_shader_ref(ctx, vs);
    release_program_shader_ref(ctx, fs);
}

fn maybe_finalize_prev_program(ctx: WebGlContext&, prev: u32) {
    if prev == WEBGL_HANDLE_NONE { return; }
    let pidx, ok = lookup_program(ctx, prev);
    if ok && ctx.programs[pidx].delete_pending {
        finalize_program_slot(ctx, pidx);
    }
}

fn delete_program(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_program(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.programs.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    let slot .= ctx.programs[idx];
    if slot.delete_pending { return; }
    if ctx.bound_program == handle {
        slot.delete_pending = true;
        return;
    }
    finalize_program_slot(ctx, idx);
}

fn attach_shader(ctx: WebGlContext&, prog: u32, shader: u32) {
    guard context_ready(ctx) else { return; }
    let pidx, pok = lookup_program(ctx, prog);
    let sidx, sok = lookup_shader(ctx, shader);
    guard pok && sok else {
        let deleted = (!pok && is_same_ctx_deleted_handle(prog, ctx.programs.len)) ||
            (!sok && is_same_ctx_deleted_handle(shader, ctx.shaders.len));
        let code = if deleted { GL_INVALID_VALUE } else { GL_INVALID_OPERATION };
        record_gl_error(ctx, code);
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
    guard context_ready(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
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
    guard context_ready(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[8192] = [0; 8192];
    let n = native_get_program_info_log(ctx.native_handle, ctx.programs[pidx].native_id, buf[..]);
    if n > 0 && n <= 8192 {
        out.append(buf[0..n]);
    }
    return true;
}

fn use_program(ctx: WebGlContext&, prog: u32) {
    guard context_ready(ctx) else { return; }
    guard !is_tfb_active_unpaused(ctx) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let prev = ctx.bound_program;
    if prog == WEBGL_HANDLE_NONE {
        ctx.bound_program = 0;
        native_use_program(ctx.native_handle, 0);
        if prev != 0 { maybe_finalize_prev_program(ctx, prev); }
        return;
    }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return;
    }
    guard ctx.programs[pidx].link_ok && !ctx.programs[pidx].delete_pending else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.bound_program = prog;
    native_use_program(ctx.native_handle, ctx.programs[pidx].native_id);
    if prev != prog { maybe_finalize_prev_program(ctx, prev); }
}

fn get_attrib_location(ctx: WebGlContext&, prog: u32, name: const u8[:]) -> i32 {
    guard context_ready(ctx) else { return -1; }
    let max_len: i64 = if is_webgl2_context(ctx) { 1024 } else { 256 };
    guard name.len <= max_len else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return -1;
    }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return -1;
    }
    guard ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return -1;
    }
    guard name.len > 0 else { return -1; }
    return native_get_attrib_location(ctx.native_handle, ctx.programs[pidx].native_id, name);
}

fn get_uniform_location(ctx: WebGlContext&, prog: u32, name: const u8[:]) -> i32 {
    guard context_ready(ctx) else { return -1; }
    let max_len: i64 = if is_webgl2_context(ctx) { 1024 } else { 256 };
    guard name.len <= max_len else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return -1;
    }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return -1;
    }
    guard ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return -1;
    }
    guard name.len > 0 else { return -1; }
    return native_get_uniform_location(ctx.native_handle, ctx.programs[pidx].native_id, name);
}

fn uniform1i(ctx: WebGlContext&, loc: i32, v0: i32) {
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard !transpose || is_webgl2_context(ctx) else {
        record_gl_error(ctx, GL_INVALID_VALUE);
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

fn reset_texture_slot(slot: TextureSlot&, nid: u32) {
    slot.alive = true;
    slot.native_id = nid;
    slot.target = 0;
    slot.width = 0;
    slot.height = 0;
    slot.depth = 1;
    slot.internal_format = GL_RGBA;
    slot.bpp = 0;
    slot.byte_len = 0;
    slot.min_filter = GL_NEAREST_MIPMAP_LINEAR;
    slot.mag_filter = GL_LINEAR;
    slot.wrap_s = GL_REPEAT;
    slot.wrap_t = GL_REPEAT;
    slot.wrap_r = GL_REPEAT;
    slot.base_level = 0;
    slot.max_level = 1000;
    slot.min_lod = -1000.0;
    slot.max_lod = 1000.0;
    slot.compare_mode = GL_NONE;
    slot.compare_func = GL_LEQUAL;
    slot.max_anisotropy = 1.0;
    slot.immutable = false;
    slot.ever_bound = false;
    slot.levels = 0;
    slot.defined_levels_mask = 0;
    slot.has_mipmaps = false;
    for i in 6 { slot.face_bytes[i] = 0; }
    for i in 96 { slot.face_level_bytes[i] = 0; }
}

fn create_texture(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            reset_texture_slot(slot, nid);
            ctx.live_textures += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.textures.len;
    ctx.textures.push(TextureSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_textures += 1;
    return encode_handle(idx, 1);
}

fn detach_fbo_object(ctx: WebGlContext&, handle: u32, is_rbo: bool) {
    for &fb in ctx.fbos {
        if !fb.alive { continue; }
        for a in 16 {
            if fb.color_attachments[a] == handle && fb.color_is_rbo[a] == is_rbo {
                fb.color_attachments[a] = 0;
                fb.color_is_rbo[a] = false;
                if a == 0 { fb.color_tex = 0; }
            }
        }
        if fb.depth_rbo == handle && fb.depth_is_rbo == is_rbo {
            fb.depth_rbo = 0;
            fb.depth_is_rbo = false;
        }
        if fb.stencil_rbo == handle && fb.stencil_is_rbo == is_rbo {
            fb.stencil_rbo = 0;
            fb.stencil_is_rbo = false;
        }
        if fb.depth_stencil_rbo == handle && fb.depth_stencil_is_rbo == is_rbo {
            fb.depth_stencil_rbo = 0;
            fb.depth_stencil_is_rbo = false;
        }
    }
}

fn delete_texture(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_texture(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.textures.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    for i in 32 {
        if ctx.bound_tex_2d[i] == handle { ctx.bound_tex_2d[i] = 0; }
        if ctx.bound_tex_cube[i] == handle { ctx.bound_tex_cube[i] = 0; }
        if ctx.bound_tex_3d[i] == handle { ctx.bound_tex_3d[i] = 0; }
        if ctx.bound_tex_2d_array[i] == handle { ctx.bound_tex_2d_array[i] = 0; }
    }
    detach_fbo_object(ctx, handle, false);
    let slot .= ctx.textures[idx];
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_texture(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.byte_len = 0;
    slot.ever_bound = false;
    slot.defined_levels_mask = 0;
    ctx.live_textures -= 1;
}

fn active_texture(ctx: WebGlContext&, unit: u32) {
    guard context_ready(ctx) else { return; }
    guard unit >= GL_TEXTURE0 && unit < GL_TEXTURE0 + WEBGL_MAX_TEX_UNITS else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.active_tex_unit = unit - GL_TEXTURE0;
    native_active_texture(ctx.native_handle, unit);
}

fn bind_texture(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_texture_target_for_ctx(ctx, target) else {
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
        slot.ever_bound = true;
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

fn tex_image_2d_face_index(target: u32) -> i64 {
    if target >= GL_TEXTURE_CUBE_MAP_POSITIVE_X && target <= GL_TEXTURE_CUBE_MAP_NEGATIVE_Z {
        return target - GL_TEXTURE_CUBE_MAP_POSITIVE_X;
    }
    return 0;
}

fn calc_unpack_2d_req_bytes(ctx: WebGlContext&, width: u64, height: u64, bpp: u64) -> u64, bool {
    if width == 0 || height == 0 {
        return 0, true;
    }
    let align:      u64 = if ctx.unpack_alignment > 0 { ctx.unpack_alignment as u64 } else { 4 };
    let row_pixels: u64 = if ctx.unpack_row_length > 0 { ctx.unpack_row_length as u64 } else { width };
    let skip_px:    u64 = if ctx.unpack_skip_pixels > 0 { ctx.unpack_skip_pixels as u64 } else { 0 };
    let skip_rows:  u64 = if ctx.unpack_skip_rows > 0 { ctx.unpack_skip_rows as u64 } else { 0 };
    let max_u64:    u64 = 0xFFFFFFFFFFFFFFFF;
    guard width <= max_u64 / bpp && row_pixels <= max_u64 / bpp else { return 0, false; }
    let row_raw = width * bpp;
    let row_unaligned = row_pixels * bpp;
    guard row_unaligned <= max_u64 - align else { return 0, false; }
    let row_stride = ((row_unaligned + align - 1) / align) * align;
    guard row_stride > 0 && skip_px <= max_u64 / bpp && skip_rows <= max_u64 / row_stride else {
        return 0, false;
    }
    let skip_px_bytes = skip_px * bpp;
    let skip_rows_bytes = skip_rows * row_stride;
    guard skip_px_bytes <= max_u64 - skip_rows_bytes else { return 0, false; }
    let base_off = skip_rows_bytes + skip_px_bytes;
    let rem_rows = height - 1;
    guard rem_rows == 0 || rem_rows <= (max_u64 - base_off) / row_stride else { return 0, false; }
    let last_row_off = base_off + rem_rows * row_stride;
    guard row_raw <= max_u64 - last_row_off else { return 0, false; }
    return last_row_off + row_raw, true;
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
    guard context_ready(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if !is_webgl2_context(ctx) && level > 0 && (width > 0 || height > 0) {
        guard is_power_of_two(width) && is_power_of_two(height) else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    guard !slot.immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }

    let req_bytes = (width as u64) * (height as u64) * bpp;
    if pixels.len > 0 {
        let unpack_req, unpack_ok = calc_unpack_2d_req_bytes(ctx, width as u64, height as u64, bpp);
        guard unpack_ok && (pixels.len as u64) >= unpack_req else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
    }
    let face = tex_image_2d_face_index(target);
    let cell = face * WEBGL_MAX_MIP_LEVELS + level;
    let old_cell = slot.face_level_bytes[cell];
    guard vram_can_replace(ctx, old_cell, req_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    vram_apply_replace(ctx, old_cell, req_bytes);
    slot.face_level_bytes[cell] = req_bytes;
    slot.face_bytes[face] = slot.face_bytes[face] - old_cell + req_bytes;
    slot.byte_len = slot.byte_len - old_cell + req_bytes;
    slot.defined_levels_mask |= (1 as u32) << (level as! u32);
    if level == 0 {
        slot.width = width as! u32;
        slot.height = height as! u32;
        slot.internal_format = internal_format;
        slot.bpp = bpp;
    }
    native_set_unpack_flags(
        ctx.native_handle,
        if ctx.unpack_flip_y { 1 } else { 0 },
        if ctx.unpack_premultiply_alpha { 1 } else { 0 },
    );
    let native_ifmt = if ctx.active_backend == WebGlActiveBackend.AngleGles2 &&
        ctx.ext_webgl_color_buffer_float &&
        internal_format == GL_RGBA &&
        format == GL_RGBA &&
        pixel_type == GL_FLOAT {
        GL_RGBA32F
    } else {
        internal_format
    };
    native_tex_image_2d(
        ctx.native_handle,
        target,
        level,
        native_ifmt,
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
    guard context_ready(ctx) else { return; }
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
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let unpack_req, unpack_ok = calc_unpack_2d_req_bytes(ctx, width as u64, height as u64, bpp);
    guard unpack_ok && (pixels.len as u64) >= unpack_req else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_set_unpack_flags(
        ctx.native_handle,
        if ctx.unpack_flip_y { 1 } else { 0 },
        if ctx.unpack_premultiply_alpha { 1 } else { 0 },
    );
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

fn apply_tex_parami(slot: TextureSlot&, pname: u32, param: i32) {
    let uv = param as! u32;
    if pname == GL_TEXTURE_MIN_FILTER { slot.min_filter = uv; }
    else if pname == GL_TEXTURE_MAG_FILTER { slot.mag_filter = uv; }
    else if pname == GL_TEXTURE_WRAP_S { slot.wrap_s = uv; }
    else if pname == GL_TEXTURE_WRAP_T { slot.wrap_t = uv; }
    else if pname == GL_TEXTURE_WRAP_R { slot.wrap_r = uv; }
    else if pname == GL_TEXTURE_BASE_LEVEL { slot.base_level = param; }
    else if pname == GL_TEXTURE_MAX_LEVEL { slot.max_level = param; }
    else if pname == GL_TEXTURE_MIN_LOD { slot.min_lod = param; }
    else if pname == GL_TEXTURE_MAX_LOD { slot.max_lod = param; }
    else if pname == GL_TEXTURE_COMPARE_MODE { slot.compare_mode = uv; }
    else if pname == GL_TEXTURE_COMPARE_FUNC { slot.compare_func = uv; }
    else if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { slot.max_anisotropy = param; }
}

fn tex_parameteri(ctx: WebGlContext&, target: u32, pname: u32, param: i32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_texture_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if (target == GL_TEXTURE_3D || target == GL_TEXTURE_2D_ARRAY) && !tf_require_webgl2(ctx) {
        return;
    }
    guard tf_is_tex_param_valid(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if tf_is_tex_param_webgl2(pname) && !tf_require_webgl2(ctx) {
        return;
    }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard param >= 1 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    apply_tex_parami(ctx.textures[idx], pname, param);
    native_tex_parameteri(ctx.native_handle, target, pname, param);
}

fn calc_mip_chain_per_face(slot: TextureSlot&, target: u32, out_levels: i64[:]) -> i64 {
    for i in 16 { out_levels[i] = 0; }
    let bpp_u = if slot.bpp > 0 { slot.bpp } else { internal_format_bytes_per_pixel(slot.internal_format) };
    let bpp = bpp_u as! i64;
    guard bpp > 0 && slot.width > 0 && slot.height > 0 else { return 0; }
    var w: i64 = slot.width;
    var h: i64 = slot.height;
    var d: i64 = if slot.depth > 0 { slot.depth } else { 1 };
    let shrink_d = target == GL_TEXTURE_3D;
    var total: i64 = 0;
    for lvl in 1..16 {
        if w <= 1 && h <= 1 && (!shrink_d || d <= 1) {
            break;
        }
        if w > 1 { w = w >> 1; }
        if h > 1 { h = h >> 1; }
        if shrink_d && d > 1 { d = d >> 1; }
        let bytes = w * h * d * bpp;
        out_levels[lvl] = bytes;
        total += bytes;
    }
    return total;
}

fn sum_texture_mip_bytes(slot: TextureSlot&, faces: i64) -> i64 {
    var total: i64 = 0;
    for f in faces {
        let base = f * 16;
        for l in 1..16 {
            total += slot.face_level_bytes[base + l] as! i64;
        }
    }
    return total;
}

fn write_texture_mip_bytes(slot: TextureSlot&, faces: i64, lvl_bytes: const i64[:], per_face: i64) {
    for f in faces {
        let base = f * 16;
        var face_old: i64 = 0;
        for l in 1..16 {
            face_old += slot.face_level_bytes[base + l] as! i64;
            slot.face_level_bytes[base + l] = lvl_bytes[l] as! u64;
        }
        slot.face_bytes[f] = slot.face_bytes[f] - (face_old as! u64) + (per_face as! u64);
    }
}

fn generate_mipmap(ctx: WebGlContext&, target: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_texture_target_for_ctx(ctx, target) else {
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
    if !is_webgl2_context(ctx) {
        guard is_power_of_two(slot.width as! i32) && is_power_of_two(slot.height as! i32) else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
    }
    if !slot.immutable {
        var lvl_bytes: i64[16] = [0; 16];
        let per_face = calc_mip_chain_per_face(slot, target, lvl_bytes[..]);
        let faces: i64 = if target == GL_TEXTURE_CUBE_MAP { 6 } else { 1 };
        let new_mip_total = (per_face * faces) as! u64;
        let old_mip_total = sum_texture_mip_bytes(slot, faces) as! u64;
        guard vram_can_replace(ctx, old_mip_total, new_mip_total) else {
            record_gl_error(ctx, GL_OUT_OF_MEMORY);
            return;
        }
        vram_apply_replace(ctx, old_mip_total, new_mip_total);
        write_texture_mip_bytes(slot, faces, lvl_bytes[..], per_face);
        slot.byte_len = slot.byte_len - old_mip_total + new_mip_total;
    }
    slot.has_mipmaps = true;
    native_generate_mipmap(ctx.native_handle, target);
}

fn create_sampler(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.min_filter = GL_NEAREST_MIPMAP_LINEAR;
            slot.mag_filter = GL_LINEAR;
            slot.wrap_s = GL_REPEAT;
            slot.wrap_t = GL_REPEAT;
            slot.wrap_r = GL_REPEAT;
            slot.min_lod = -1000.0;
            slot.max_lod = 1000.0;
            slot.compare_mode = GL_NONE;
            slot.compare_func = GL_LEQUAL;
            slot.max_anisotropy = 1.0;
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
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_sampler(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.samplers.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.ever_bound = false;
            slot.element_array_buffer = 0;
            slot.enabled_attrib_mask = 0;
            for a in 16 { slot.attribs[a] = VertexAttribState { .. }; }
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
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_vao(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.vaos.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    if ctx.bound_vao == handle {
        ctx.bound_vao = 0;
        native_bind_vertex_array(ctx.native_handle, 0);
    }
    let slot .= ctx.vaos[idx];
    let prev_ebo = slot.element_array_buffer;
    var prev_bufs: u32[16] = [0; 16];
    for a in 16 {
        prev_bufs[a] = slot.attribs[a].buffer;
        slot.attribs[a] = VertexAttribState { .. };
    }
    native_delete_vertex_array(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.ever_bound = false;
    slot.element_array_buffer = 0;
    slot.enabled_attrib_mask = 0;
    ctx.live_vaos -= 1;
    maybe_finalize_deleted_buffer(ctx, prev_ebo);
    for a in 16 {
        maybe_finalize_deleted_buffer(ctx, prev_bufs[a]);
    }
}

fn bind_vertex_array(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) else { return; }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_vao(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.vaos[idx].ever_bound = true;
        nid = ctx.vaos[idx].native_id;
    }
    ctx.bound_vao = handle;
    native_bind_vertex_array(ctx.native_handle, nid);
}

fn enable_vertex_attrib_array(ctx: WebGlContext&, index: u32) {
    guard context_ready(ctx) else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bit: u32 = 1 << index;
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            ctx.vaos[vidx].enabled_attrib_mask |= bit;
            ctx.vaos[vidx].attribs[ai].enabled = true;
        }
    } else {
        ctx.default_vao_enabled_attribs |= bit;
        ctx.default_vao_attribs[ai].enabled = true;
    }
    native_enable_vertex_attrib_array(ctx.native_handle, index);
}

fn disable_vertex_attrib_array(ctx: WebGlContext&, index: u32) {
    guard context_ready(ctx) else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let mask: u32 = ~(1 << index);
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            ctx.vaos[vidx].enabled_attrib_mask &= mask;
            ctx.vaos[vidx].attribs[ai].enabled = false;
        }
    } else {
        ctx.default_vao_enabled_attribs &= mask;
        ctx.default_vao_attribs[ai].enabled = false;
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
    guard context_ready(ctx) else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard size >= 1 && size <= 4 && stride >= 0 && stride <= 255 && offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard is_valid_attrib_type(data_type) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard ctx.bound_array_buffer != WEBGL_HANDLE_NONE || offset == 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let ai = index as i64;
    var prev_buf: u32 = WEBGL_HANDLE_NONE;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            let a .= ctx.vaos[vidx].attribs[ai];
            prev_buf = a.buffer;
            a.buffer = ctx.bound_array_buffer;
            a.size = size;
            a.data_type = data_type;
            a.normalized = normalized;
            a.integer = false;
            a.stride = stride;
            a.offset = offset;
        }
    } else {
        let a .= ctx.default_vao_attribs[ai];
        prev_buf = a.buffer;
        a.buffer = ctx.bound_array_buffer;
        a.size = size;
        a.data_type = data_type;
        a.normalized = normalized;
        a.integer = false;
        a.stride = stride;
        a.offset = offset;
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
    if prev_buf != WEBGL_HANDLE_NONE && prev_buf != ctx.bound_array_buffer {
        maybe_finalize_deleted_buffer(ctx, prev_buf);
    }
}

// ---- Framebuffers & Renderbuffers ------------------------------------------

fn reset_fbo_slot(slot: FboSlot&, nid: u32) {
    slot.alive = true;
    slot.native_id = nid;
    slot.ever_bound = false;
    slot.color_tex = 0;
    for i in 16 {
        slot.color_attachments[i] = 0;
        slot.color_is_rbo[i] = false;
        slot.draw_buffers[i] = if i == 0 { GL_COLOR_ATTACHMENT0 } else { GL_NONE };
    }
    slot.depth_rbo = 0;
    slot.depth_is_rbo = false;
    slot.stencil_rbo = 0;
    slot.stencil_is_rbo = false;
    slot.depth_stencil_rbo = 0;
    slot.depth_stencil_is_rbo = false;
    slot.read_buffer = GL_COLOR_ATTACHMENT0;
    slot.status = GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT;
}

fn create_framebuffer(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            reset_fbo_slot(slot, nid);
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
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_fbo(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.fbos.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    let was_draw = ctx.bound_draw_fbo == handle;
    let was_read = ctx.bound_read_fbo == handle;
    if was_draw { ctx.bound_draw_fbo = 0; }
    if was_read { ctx.bound_read_fbo = 0; }
    if ctx.active_backend == WebGlActiveBackend.AngleGles2 {
        if was_draw || was_read {
            native_bind_framebuffer(ctx.native_handle, GL_FRAMEBUFFER, 0);
        }
    } else {
        if was_draw {
            native_bind_framebuffer(ctx.native_handle, GL_DRAW_FRAMEBUFFER, 0);
        }
        if was_read {
            native_bind_framebuffer(ctx.native_handle, GL_READ_FRAMEBUFFER, 0);
        }
    }
    let slot .= ctx.fbos[idx];
    native_delete_framebuffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.ever_bound = false;
    ctx.live_fbos -= 1;
}

fn bind_framebuffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) else {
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
        ctx.fbos[idx].ever_bound = true;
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

fn record_fbo_attachment(slot: FboSlot&, attachment: u32, handle: u32, is_rbo: bool) {
    if attachment >= GL_COLOR_ATTACHMENT0 && attachment <= GL_COLOR_ATTACHMENT15 {
        let ci = (attachment - GL_COLOR_ATTACHMENT0) as i64;
        slot.color_attachments[ci] = handle;
        slot.color_is_rbo[ci] = is_rbo;
        if ci == 0 {
            slot.color_tex = if is_rbo { 0 } else { handle };
        }
    } else if attachment == GL_DEPTH_ATTACHMENT {
        slot.depth_rbo = handle;
        slot.depth_is_rbo = is_rbo;
    } else if attachment == GL_STENCIL_ATTACHMENT {
        slot.stencil_rbo = handle;
        slot.stencil_is_rbo = is_rbo;
    } else if attachment == GL_DEPTH_STENCIL_ATTACHMENT {
        slot.depth_stencil_rbo = handle;
        slot.depth_stencil_is_rbo = is_rbo;
    }
}

fn framebuffer_texture_2d(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    tex_target: u32,
    texture:    u32,
    level:      i32,
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) && is_valid_fbo_attachment_for_ctx(ctx, attachment) &&
        is_valid_tex_image_2d_target(tex_target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && (is_webgl2_context(ctx) || level == 0) else {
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
    record_fbo_attachment(ctx.fbos[fidx], attachment, texture, false);
    native_framebuffer_texture_2d(ctx.native_handle, target, attachment, tex_target, tex_nid, level);
}

fn framebuffer_renderbuffer(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    rbo_target: u32,
    rbo:        u32,
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) && is_valid_fbo_attachment_for_ctx(ctx, attachment) &&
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
    record_fbo_attachment(ctx.fbos[fidx], attachment, rbo, true);
    native_framebuffer_renderbuffer(ctx.native_handle, target, attachment, rbo_target, rbo_nid);
}

fn check_framebuffer_status(ctx: WebGlContext&, target: u32) -> u32 {
    guard context_ready(ctx) else { return 0; }
    guard is_valid_fbo_target_for_ctx(ctx, target) else {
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
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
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
            slot.ever_bound = false;
            slot.internal_format = GL_RGBA4;
            slot.width = 0;
            slot.height = 0;
            slot.samples = 0;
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
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    let idx, ok = lookup_rbo(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.rbos.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    if ctx.bound_rbo == handle {
        ctx.bound_rbo = 0;
        native_bind_renderbuffer(ctx.native_handle, GL_RENDERBUFFER, 0);
    }
    detach_fbo_object(ctx, handle, true);
    let slot .= ctx.rbos[idx];
    vram_apply_replace(ctx, slot.byte_len, 0);
    native_delete_renderbuffer(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.ever_bound = false;
    slot.byte_len = 0;
    ctx.live_rbos -= 1;
}

fn bind_renderbuffer(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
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
        ctx.rbos[idx].ever_bound = true;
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
    guard context_ready(ctx) else { return; }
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
    slot.samples = 0;
    slot.byte_len = req_bytes;
    native_renderbuffer_storage(ctx.native_handle, target, internal_format, width, height);
}

// ---- Viewport, Scissor, Clear, Pipeline State & Draw -----------------------

fn viewport(ctx: WebGlContext&, x: i32, y: i32, width: i32, height: i32) {
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
    ctx.clear_r = r;
    ctx.clear_g = g;
    ctx.clear_b = b;
    ctx.clear_a = a;
    native_clear_color(ctx.native_handle, r, g, b, a);
}

fn clear_depth(ctx: WebGlContext&, depth: f32) {
    guard context_ready(ctx) else { return; }
    ctx.clear_depth = depth;
    native_clear_depth(ctx.native_handle, depth);
}

fn clear_stencil(ctx: WebGlContext&, s: i32) {
    guard context_ready(ctx) else { return; }
    ctx.clear_stencil = s;
    native_clear_stencil(ctx.native_handle, s);
}

fn clear(ctx: WebGlContext&, mask: u32) {
    guard context_ready(ctx) else { return; }
    let allowed = GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT | GL_STENCIL_BUFFER_BIT;
    guard (mask & ~allowed) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_clear(ctx.native_handle, mask);
}

fn set_cap_state(ctx: WebGlContext&, cap: u32, on: bool) -> bool {
    if cap == GL_BLEND { ctx.blend_enabled = on; return true; }
    if cap == GL_DEPTH_TEST { ctx.depth_test_enabled = on; return true; }
    if cap == GL_STENCIL_TEST { ctx.stencil_test_enabled = on; return true; }
    if cap == GL_CULL_FACE { ctx.cull_face_enabled = on; return true; }
    if cap == GL_SCISSOR_TEST { ctx.scissor_test_enabled = on; return true; }
    if cap == GL_DITHER { ctx.dither_enabled = on; return true; }
    if cap == GL_POLYGON_OFFSET_FILL { ctx.polygon_offset_fill_enabled = on; return true; }
    if cap == GL_SAMPLE_ALPHA_TO_COVERAGE { ctx.sample_alpha_to_coverage_enabled = on; return true; }
    if cap == GL_SAMPLE_COVERAGE { ctx.sample_coverage_enabled = on; return true; }
    if cap == GL_RASTERIZER_DISCARD { ctx.rasterizer_discard_enabled = on; return true; }
    if cap == GL_PRIMITIVE_RESTART_FIXED_INDEX {
        ctx.primitive_restart_fixed_index_enabled = on;
        return true;
    }
    return false;
}

fn enable(ctx: WebGlContext&, cap: u32) {
    guard context_ready(ctx) else { return; }
    guard set_cap_state(ctx, cap, true) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_enable(ctx.native_handle, cap);
}

fn disable(ctx: WebGlContext&, cap: u32) {
    guard context_ready(ctx) else { return; }
    guard set_cap_state(ctx, cap, false) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_disable(ctx.native_handle, cap);
}

fn blend_func(ctx: WebGlContext&, sfactor: u32, dfactor: u32) {
    guard context_ready(ctx) else { return; }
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
    guard context_ready(ctx) else { return; }
    guard is_valid_depth_func(func) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.depth_func_mode = func;
    native_depth_func(ctx.native_handle, func);
}

fn cull_face(ctx: WebGlContext&, mode: u32) {
    guard context_ready(ctx) else { return; }
    guard mode == GL_FRONT || mode == GL_BACK || mode == GL_FRONT_AND_BACK else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.cull_face_mode = mode;
    native_cull_face(ctx.native_handle, mode);
}

fn front_face(ctx: WebGlContext&, mode: u32) {
    guard context_ready(ctx) else { return; }
    guard mode == GL_CW || mode == GL_CCW else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.front_face_mode = mode;
    native_front_face(ctx.native_handle, mode);
}

fn current_program_active_attribs_mask(ctx: WebGlContext&) -> u32 {
    let pidx, pok = lookup_program(ctx, ctx.bound_program);
    guard pok else { return 0xFFFF; }
    return native_program_active_attribs_mask(ctx.native_handle, ctx.programs[pidx].native_id);
}

fn check_single_attrib_vbo(
    ctx:            WebGlContext&,
    a:              VertexAttribState&,
    active_in_prog: bool,
    first:          i32,
    count:          i32,
    instanced:      bool,
    instance_count: i32,
) -> bool {
    if !a.enabled { return true; }
    let bidx, bok = lookup_buffer_retained(ctx, a.buffer);
    guard bok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if !active_in_prog { return true; }
    let elem_bytes = if a.data_type == GL_INT_2_10_10_10_REV ||
        a.data_type == GL_UNSIGNED_INT_2_10_10_10_REV {
        4 as u64
    } else {
        (a.size as u64) * attrib_type_byte_size(a.data_type)
    };
    guard elem_bytes > 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let eff_stride = if a.stride == 0 { elem_bytes } else { a.stride as u64 };
    let max_idx: u64 = if a.divisor == 0 {
        (first as u64) + (count as u64) - 1
    } else if instanced {
        ((instance_count as u64) - 1) / a.divisor
    } else {
        0
    };
    let buf_len = ctx.buffers[bidx].byte_len;
    guard a.offset <= buf_len && elem_bytes <= buf_len - a.offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let avail = buf_len - a.offset - elem_bytes;
    guard max_idx == 0 || eff_stride <= avail / max_idx else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn validate_draw_arrays_vbos(
    ctx:            WebGlContext&,
    first:          i32,
    count:          i32,
    instanced:      bool,
    instance_count: i32,
) -> bool {
    if count == 0 || (instanced && instance_count == 0) {
        return true;
    }
    let active_mask = current_program_active_attribs_mask(ctx);
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, vok = lookup_vao(ctx, ctx.bound_vao);
        guard vok else { return true; }
        for i in 16 {
            let is_act = (active_mask & ((1 as u32) << (i as! u32))) != 0;
            guard check_single_attrib_vbo(ctx, ctx.vaos[vidx].attribs[i], is_act, first, count, instanced, instance_count) else {
                return false;
            }
        }
        return true;
    }
    for i in 16 {
        let is_act = (active_mask & ((1 as u32) << (i as! u32))) != 0;
        guard check_single_attrib_vbo(ctx, ctx.default_vao_attribs[i], is_act, first, count, instanced, instance_count) else {
            return false;
        }
    }
    return true;
}

fn validate_draw_elements_bounds(
    ctx:        WebGlContext&,
    count:      i32,
    index_type: u32,
    offset:     u64,
) -> bool {
    guard offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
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
    let idx, ok = lookup_buffer_retained(ctx, ebo_h);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if count == 0 {
        return true;
    }
    let req = (count as u64) * elem_sz;
    let ebo_len = ctx.buffers[idx].byte_len;
    guard offset <= ebo_len && req <= ebo_len - offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn texture_bound_in_unit_mask(ctx: WebGlContext&, tex_handle: u32, unit_mask: u32) -> bool {
    guard tex_handle != WEBGL_HANDLE_NONE && unit_mask != 0 else { return false; }
    for i in 32 {
        let bit: u32 = 1 << (i as! u32);
        if (unit_mask & bit) == 0 { continue; }
        if ctx.bound_tex_2d[i] == tex_handle || ctx.bound_tex_cube[i] == tex_handle ||
            ctx.bound_tex_3d[i] == tex_handle || ctx.bound_tex_2d_array[i] == tex_handle {
            return true;
        }
    }
    return false;
}

fn validate_draw_feedback_loop(ctx: WebGlContext&) -> bool {
    if ctx.bound_draw_fbo == WEBGL_HANDLE_NONE {
        return true;
    }
    let fidx, fok = lookup_fbo(ctx, ctx.bound_draw_fbo);
    guard fok else { return true; }
    let pidx, pok = lookup_program(ctx, ctx.bound_program);
    guard pok else { return true; }
    let unit_mask = native_program_sampler_units_mask(ctx.native_handle, ctx.programs[pidx].native_id);
    if unit_mask == 0 {
        return true;
    }
    let fbo .= ctx.fbos[fidx];
    for i in 16 {
        let att = fbo.color_attachments[i];
        if !fbo.color_is_rbo[i] && texture_bound_in_unit_mask(ctx, att, unit_mask) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return false;
        }
    }
    if !fbo.depth_is_rbo && texture_bound_in_unit_mask(ctx, fbo.depth_rbo, unit_mask) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if !fbo.stencil_is_rbo && texture_bound_in_unit_mask(ctx, fbo.stencil_rbo, unit_mask) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if !fbo.depth_stencil_is_rbo && texture_bound_in_unit_mask(ctx, fbo.depth_stencil_rbo, unit_mask) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn check_single_attrib_for_max_idx(
    ctx:            WebGlContext&,
    a:              VertexAttribState&,
    active_in_prog: bool,
    has_vertex:     bool,
    max_vertex_idx: u32,
    instance_count: i32,
) -> bool {
    if !a.enabled { return true; }
    let bidx, bok = lookup_buffer_retained(ctx, a.buffer);
    guard bok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if !active_in_prog { return true; }
    if a.divisor == 0 && !has_vertex { return true; }
    let elem_bytes = if a.data_type == GL_INT_2_10_10_10_REV ||
        a.data_type == GL_UNSIGNED_INT_2_10_10_10_REV {
        4 as u64
    } else {
        (a.size as u64) * attrib_type_byte_size(a.data_type)
    };
    guard elem_bytes > 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let eff_stride = if a.stride == 0 { elem_bytes } else { a.stride as u64 };
    let need_idx: u64 = if a.divisor == 0 {
        max_vertex_idx
    } else {
        ((instance_count as u64) - 1) / a.divisor
    };
    let buf_len = ctx.buffers[bidx].byte_len;
    guard a.offset <= buf_len && elem_bytes <= buf_len - a.offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let avail = buf_len - a.offset - elem_bytes;
    guard need_idx == 0 || eff_stride <= avail / need_idx else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn validate_draw_elements_vbo_bounds(
    ctx:            WebGlContext&,
    count:          i32,
    index_type:     u32,
    offset:         u64,
    instance_count: i32,
) -> bool {
    guard instance_count >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    guard validate_draw_elements_bounds(ctx, count, index_type, offset) else { return false; }
    if count == 0 || instance_count == 0 {
        return true;
    }
    let ebo_h = current_element_array_buffer(ctx);
    let eidx, eok = lookup_buffer_retained(ctx, ebo_h);
    guard eok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var max_vertex_idx: u32 = 0;
    let scan = native_ebo_max_index(
        ctx.native_handle,
        ctx.buffers[eidx].native_id,
        count,
        index_type,
        offset,
        if ctx.primitive_restart_fixed_index_enabled { 1 } else { 0 },
        max_vertex_idx,
    );
    guard scan >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let has_vertex = scan > 0;
    let active_mask = current_program_active_attribs_mask(ctx);
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, vok = lookup_vao(ctx, ctx.bound_vao);
        guard vok else { return true; }
        for i in 16 {
            let is_act = (active_mask & ((1 as u32) << (i as! u32))) != 0;
            guard check_single_attrib_for_max_idx(
                ctx,
                ctx.vaos[vidx].attribs[i],
                is_act,
                has_vertex,
                max_vertex_idx,
                instance_count,
            ) else {
                return false;
            }
        }
        return true;
    }
    for i in 16 {
        let is_act = (active_mask & ((1 as u32) << (i as! u32))) != 0;
        guard check_single_attrib_for_max_idx(
            ctx,
            ctx.default_vao_attribs[i],
            is_act,
            has_vertex,
            max_vertex_idx,
            instance_count,
        ) else {
            return false;
        }
    }
    return true;
}

fn draw_arrays(ctx: WebGlContext&, mode: u32, first: i32, count: i32) {
    guard context_ready(ctx) else { return; }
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
    guard validate_draw_feedback_loop(ctx) else { return; }
    guard validate_draw_arrays_vbos(ctx, first, count, false, 1) else { return; }
    native_draw_arrays(ctx.native_handle, mode, first, count);
}

fn draw_elements(ctx: WebGlContext&, mode: u32, count: i32, index_type: u32, offset: u64) {
    guard context_ready(ctx) else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard count >= 0 && offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard validate_draw_feedback_loop(ctx) else { return; }
    guard validate_draw_elements_vbo_bounds(ctx, count, index_type, offset, 1) else { return; }
    guard (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_draw_elements(ctx.native_handle, mode, count, index_type, offset);
}

fn draw_arrays_instanced(
    ctx:            WebGlContext&,
    mode:           u32,
    first:          i32,
    count:          i32,
    instance_count: i32,
) {
    guard context_ready(ctx) else { return; }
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
    guard validate_draw_feedback_loop(ctx) else { return; }
    guard validate_draw_arrays_vbos(ctx, first, count, true, instance_count) else { return; }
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
    guard context_ready(ctx) else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard count >= 0 && instance_count >= 0 && offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard validate_draw_feedback_loop(ctx) else { return; }
    guard validate_draw_elements_vbo_bounds(ctx, count, index_type, offset, instance_count) else {
        return;
    }
    guard (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_draw_elements_instanced(
        ctx.native_handle,
        mode,
        count,
        index_type,
        offset,
        instance_count,
    );
}

fn read_framebuffer_dims(ctx: WebGlContext&) -> u32, u32, bool {
    if ctx.bound_read_fbo == WEBGL_HANDLE_NONE {
        return ctx.width, ctx.height, true;
    }
    let fidx, fok = lookup_fbo(ctx, ctx.bound_read_fbo);
    guard fok else { return 0, 0, false; }
    let fbo .= ctx.fbos[fidx];
    guard fbo.read_buffer >= GL_COLOR_ATTACHMENT0 && fbo.read_buffer <= GL_COLOR_ATTACHMENT15 else {
        return 0, 0, false;
    }
    let ci = (fbo.read_buffer - GL_COLOR_ATTACHMENT0) as i64;
    let att_h = fbo.color_attachments[ci];
    guard att_h != WEBGL_HANDLE_NONE else { return 0, 0, false; }
    if fbo.color_is_rbo[ci] {
        let ridx, rok = lookup_rbo(ctx, att_h);
        guard rok else { return 0, 0, false; }
        return ctx.rbos[ridx].width, ctx.rbos[ridx].height, true;
    }
    let tidx, tok = lookup_texture(ctx, att_h);
    guard tok else { return 0, 0, false; }
    return ctx.textures[tidx].width, ctx.textures[tidx].height, true;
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
    guard context_ready(ctx) else { return false; }
    guard x >= 0 && y >= 0 && width > 0 && height > 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    let fb_w, fb_h, fb_ok = read_framebuffer_dims(ctx);
    guard fb_ok else {
        record_gl_error(ctx, GL_INVALID_FRAMEBUFFER_OPERATION);
        return false;
    }
    let xend = (x as u64) + (width as u64);
    let yend = (y as u64) + (height as u64);
    guard xend <= fb_w && yend <= fb_h else {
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
