// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 pipeline state, masks, blending, stencil, rasterization,
// pixel store, shader/program introspection, remaining uniforms, generic
// vertex attributes, is* predicates, get* state/object queries, and extensions.
namespace webgl;

import .constants;
import .state;
import .extensions;

// ---- C11 bridge extern declarations (shim/bridge_pipeline_queries.c) -------

extern fn native_flush(handle: u32) = "webgl_bridge_flush";
extern fn native_finish(handle: u32) = "webgl_bridge_finish";
extern fn native_hint(handle: u32, target: u32, mode: u32) = "webgl_bridge_hint";
extern fn native_pixel_storei(handle: u32, pname: u32, param: i32) = "webgl_bridge_pixel_storei";
extern fn native_get_supported_extensions(
    handle: u32,
    dst:    u8[:],
) -> i32 = "webgl_bridge_get_supported_extensions";

extern fn native_color_mask(handle: u32, r: i32, g: i32, b: i32, a: i32) = "webgl_bridge_color_mask";
extern fn native_depth_mask(handle: u32, flag: i32) = "webgl_bridge_depth_mask";
extern fn native_stencil_mask(handle: u32, mask: u32) = "webgl_bridge_stencil_mask";
extern fn native_stencil_mask_separate(
    handle: u32,
    face:   u32,
    mask:   u32,
) = "webgl_bridge_stencil_mask_separate";
extern fn native_blend_color(handle: u32, r: f32, g: f32, b: f32, a: f32) = "webgl_bridge_blend_color";
extern fn native_blend_equation(handle: u32, mode: u32) = "webgl_bridge_blend_equation";
extern fn native_blend_equation_separate(
    handle:     u32,
    mode_rgb:   u32,
    mode_alpha: u32,
) = "webgl_bridge_blend_equation_separate";
extern fn native_blend_func_separate(
    handle:    u32,
    src_rgb:   u32,
    dst_rgb:   u32,
    src_alpha: u32,
    dst_alpha: u32,
) = "webgl_bridge_blend_func_separate";
extern fn native_stencil_func(
    handle:  u32,
    func:    u32,
    ref_val: i32,
    mask:    u32,
) = "webgl_bridge_stencil_func";
extern fn native_stencil_func_separate(
    handle:  u32,
    face:    u32,
    func:    u32,
    ref_val: i32,
    mask:    u32,
) = "webgl_bridge_stencil_func_separate";
extern fn native_stencil_op(
    handle: u32,
    fail:   u32,
    zfail:  u32,
    zpass:  u32,
) = "webgl_bridge_stencil_op";
extern fn native_stencil_op_separate(
    handle: u32,
    face:   u32,
    fail:   u32,
    zfail:  u32,
    zpass:  u32,
) = "webgl_bridge_stencil_op_separate";
extern fn native_depth_range(handle: u32, z_near: f32, z_far: f32) = "webgl_bridge_depth_range";
extern fn native_line_width(handle: u32, width: f32) = "webgl_bridge_line_width";
extern fn native_polygon_offset(handle: u32, factor: f32, units: f32) = "webgl_bridge_polygon_offset";
extern fn native_sample_coverage(handle: u32, value: f32, invert: i32) = "webgl_bridge_sample_coverage";

extern fn native_bind_attrib_location(
    handle:  u32,
    prog_id: u32,
    index:   u32,
    name:    const u8[:],
) = "webgl_bridge_bind_attrib_location";
extern fn native_detach_shader(
    handle:    u32,
    prog_id:   u32,
    shader_id: u32,
) = "webgl_bridge_detach_shader";
extern fn native_validate_program(handle: u32, prog_id: u32) -> i32 = "webgl_bridge_validate_program";

extern fn native_uniform2i(handle: u32, loc: i32, v0: i32, v1: i32) = "webgl_bridge_uniform2i";
extern fn native_uniform3i(handle: u32, loc: i32, v0: i32, v1: i32, v2: i32) = "webgl_bridge_uniform3i";
extern fn native_uniform4i(
    handle: u32,
    loc:    i32,
    v0:     i32,
    v1:     i32,
    v2:     i32,
    v3:     i32,
) = "webgl_bridge_uniform4i";
extern fn native_uniform_iv(
    handle: u32,
    loc:    i32,
    comps:  i32,
    value:  const i32[:],
) = "webgl_bridge_uniform_iv";
extern fn native_uniform_fv(
    handle: u32,
    loc:    i32,
    comps:  i32,
    value:  const f32[:],
) = "webgl_bridge_uniform_fv";
extern fn native_uniform1ui(handle: u32, loc: i32, v0: u32) = "webgl_bridge_uniform1ui";
extern fn native_uniform2ui(handle: u32, loc: i32, v0: u32, v1: u32) = "webgl_bridge_uniform2ui";
extern fn native_uniform3ui(handle: u32, loc: i32, v0: u32, v1: u32, v2: u32) = "webgl_bridge_uniform3ui";
extern fn native_uniform4ui(
    handle: u32,
    loc:    i32,
    v0:     u32,
    v1:     u32,
    v2:     u32,
    v3:     u32,
) = "webgl_bridge_uniform4ui";
extern fn native_uniform_uiv(
    handle: u32,
    loc:    i32,
    comps:  i32,
    value:  const u32[:],
) = "webgl_bridge_uniform_uiv";
extern fn native_uniform_matrix_fv(
    handle:    u32,
    loc:       i32,
    cols:      i32,
    rows:      i32,
    transpose: i32,
    value:     const f32[:],
) = "webgl_bridge_uniform_matrix_fv";

extern fn native_vertex_attrib4f(
    handle: u32,
    index:  u32,
    x:      f32,
    y:      f32,
    z:      f32,
    w:      f32,
) = "webgl_bridge_vertex_attrib4f";
extern fn native_vertex_attrib_i4i(
    handle: u32,
    index:  u32,
    x:      i32,
    y:      i32,
    z:      i32,
    w:      i32,
) = "webgl_bridge_vertex_attrib_i4i";
extern fn native_vertex_attrib_i4ui(
    handle: u32,
    index:  u32,
    x:      u32,
    y:      u32,
    z:      u32,
    w:      u32,
) = "webgl_bridge_vertex_attrib_i4ui";

extern fn native_get_integerv(handle: u32, pname: u32, dst: i32[:]) -> i32 = "webgl_bridge_get_integerv";
extern fn native_get_integer64v(handle: u32, pname: u32, dst: i64[:]) -> i32 = "webgl_bridge_get_integer64v";
extern fn native_get_floatv(handle: u32, pname: u32, dst: f32[:]) -> i32 = "webgl_bridge_get_floatv";
extern fn native_get_string(handle: u32, pname: u32, dst: u8[:]) -> i32 = "webgl_bridge_get_string";
extern fn native_get_framebuffer_attachment_param(
    handle:     u32,
    target:     u32,
    attachment: u32,
    pname:      u32,
) -> i32 = "webgl_bridge_get_framebuffer_attachment_param";
extern fn native_get_shader_iv(handle: u32, shader_id: u32, pname: u32) -> i32 = "webgl_bridge_get_shader_iv";
extern fn native_get_shader_precision_format(
    handle:         u32,
    shader_type:    u32,
    precision_type: u32,
    out_min:        i32&,
    out_max:        i32&,
    out_prec:       i32&,
) -> i32 = "webgl_bridge_get_shader_precision_format";
extern fn native_get_shader_source_chunk(
    handle:    u32,
    shader_id: u32,
    offset:    u32,
    dst:       u8[:],
) -> i32 = "webgl_bridge_get_shader_source_chunk";
extern fn native_get_program_iv(handle: u32, prog_id: u32, pname: u32) -> i32 = "webgl_bridge_get_program_iv";
extern fn native_get_active_attrib(
    handle:   u32,
    prog_id:  u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    dst_name: u8[:],
) -> i32 = "webgl_bridge_get_active_attrib";
extern fn native_get_active_uniform(
    handle:   u32,
    prog_id:  u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    dst_name: u8[:],
) -> i32 = "webgl_bridge_get_active_uniform";
extern fn native_get_uniform_fv(
    handle:  u32,
    prog_id: u32,
    loc:     i32,
    dst:     f32[:],
) -> i32 = "webgl_bridge_get_uniform_fv";
extern fn native_get_uniform_iv(
    handle:  u32,
    prog_id: u32,
    loc:     i32,
    dst:     i32[:],
) -> i32 = "webgl_bridge_get_uniform_iv";
extern fn native_get_uniform_uiv(
    handle:  u32,
    prog_id: u32,
    loc:     i32,
    dst:     u32[:],
) -> i32 = "webgl_bridge_get_uniform_uiv";

// ---- Context / Misc / Extensions / Pixel Store -----------------------------

fn get_context_attributes(ctx: WebGlContext&) -> WebGlContextAttributes {
    guard ctx.initialized && !ctx.context_lost else {
        return WebGlContextAttributes { .. };
    }
    return ctx.attrs;
}

fn is_context_lost(ctx: WebGlContext&) -> bool {
    return !ctx.initialized || ctx.context_lost;
}

fn get_supported_extensions(ctx: WebGlContext&, out: u8[>..]&) -> bool {
    if out.len > 0 { out.clear(); }
    guard context_ready(ctx) else { return false; }
    var buf: u8[4096] = [0; 4096];
    let n = native_get_supported_extensions(ctx.native_handle, buf[..]);
    if n > 0 && n <= 4096 {
        out.append(buf[0..n]);
    }
    return true;
}

fn mark_extension_enabled(ctx: WebGlContext&, name: const u8[:]) {
    if name == "EXT_texture_filter_anisotropic" {
        ctx.ext_anisotropic = true;
    } else if name == "WEBGL_debug_renderer_info" {
        ctx.ext_debug_renderer_info = true;
    } else if name == "WEBGL_lose_context" {
        ctx.ext_lose_context = true;
    } else if name == "KHR_parallel_shader_compile" {
        ctx.ext_parallel_shader_compile = true;
    } else if name == "WEBGL_multi_draw" {
        ctx.ext_multi_draw = true;
        if !is_webgl2_context(ctx) {
            ctx.ext_instanced_arrays = true;
        }
    } else if name == "EXT_disjoint_timer_query_webgl2" {
        ctx.ext_disjoint_timer_query = true;
    } else if name == "EXT_color_buffer_float" {
        ctx.ext_color_buffer_float = true;
    } else if name == "EXT_color_buffer_half_float" {
        ctx.ext_color_buffer_half_float = true;
    } else if name == "OES_texture_float_linear" {
        ctx.ext_texture_float_linear = true;
    } else if name == "OES_vertex_array_object" {
        ctx.ext_oes_vao = true;
    } else if name == "OES_standard_derivatives" {
        ctx.ext_standard_derivatives = true;
    } else if name == "ANGLE_instanced_arrays" {
        ctx.ext_instanced_arrays = true;
    } else if name == "OES_texture_half_float" {
        ctx.ext_oes_texture_half_float = true;
    } else if name == "OES_texture_float" {
        ctx.ext_oes_texture_float = true;
    } else if name == "WEBGL_color_buffer_float" {
        ctx.ext_webgl_color_buffer_float = true;
    } else if name == "EXT_float_blend" {
        ctx.ext_float_blend = true;
    }
}

fn get_extension(ctx: WebGlContext&, name: const u8[:]) -> bool {
    guard context_ready(ctx) && name.len > 0 else { return false; }
    guard request_extension_native(ctx.native_handle, name) != 0 else { return false; }
    mark_extension_enabled(ctx, name);
    return true;
}

fn flush(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    native_flush(ctx.native_handle);
}

fn finish(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    native_finish(ctx.native_handle);
}

fn hint(ctx: WebGlContext&, target: u32, mode: u32) {
    guard context_ready(ctx) else { return; }
    guard mode == GL_DONT_CARE || mode == GL_FASTEST || mode == GL_NICEST else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if target == GL_GENERATE_MIPMAP_HINT {
        ctx.generate_mipmap_hint = mode;
    } else if target == GL_FRAGMENT_SHADER_DERIVATIVE_HINT &&
        (is_webgl2_context(ctx) || ctx.ext_standard_derivatives) {
        ctx.fragment_derivative_hint = mode;
    } else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_hint(ctx.native_handle, target, mode);
}

fn pixel_store_webgl2(ctx: WebGlContext&, pname: u32, param: i32) -> bool {
    guard is_webgl2_context(ctx) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard param >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if pname == GL_PACK_ROW_LENGTH { ctx.pack_row_length = param; }
    else if pname == GL_PACK_SKIP_PIXELS { ctx.pack_skip_pixels = param; }
    else if pname == GL_PACK_SKIP_ROWS { ctx.pack_skip_rows = param; }
    else if pname == GL_UNPACK_ROW_LENGTH { ctx.unpack_row_length = param; }
    else if pname == GL_UNPACK_SKIP_PIXELS { ctx.unpack_skip_pixels = param; }
    else if pname == GL_UNPACK_SKIP_ROWS { ctx.unpack_skip_rows = param; }
    else if pname == GL_UNPACK_IMAGE_HEIGHT { ctx.unpack_image_height = param; }
    else if pname == GL_UNPACK_SKIP_IMAGES { ctx.unpack_skip_images = param; }
    else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    return true;
}

fn pixel_storei(ctx: WebGlContext&, pname: u32, param: i32) {
    guard context_ready(ctx) else { return; }
    // WebGL-only unpack transform flags are synced to the C bridge for CPU unpack transforms.
    if pname == GL_UNPACK_FLIP_Y_WEBGL {
        ctx.unpack_flip_y = param != 0;
        native_pixel_storei(ctx.native_handle, pname, if param != 0 { 1 } else { 0 });
        return;
    }
    if pname == GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL {
        ctx.unpack_premultiply_alpha = param != 0;
        native_pixel_storei(ctx.native_handle, pname, if param != 0 { 1 } else { 0 });
        return;
    }
    if pname == GL_UNPACK_COLORSPACE_CONVERSION_WEBGL {
        let u = param as! u32;
        guard u == GL_NONE || u == GL_BROWSER_DEFAULT_WEBGL else {
            record_gl_error(ctx, GL_INVALID_ENUM);
            return;
        }
        ctx.unpack_colorspace_conversion = u;
        return;
    }
    if pname == GL_PACK_ALIGNMENT || pname == GL_UNPACK_ALIGNMENT {
        guard param == 1 || param == 2 || param == 4 || param == 8 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        if pname == GL_PACK_ALIGNMENT { ctx.pack_alignment = param; }
        else { ctx.unpack_alignment = param; }
        native_pixel_storei(ctx.native_handle, pname, param);
        return;
    }
    guard pixel_store_webgl2(ctx, pname, param) else { return; }
    native_pixel_storei(ctx.native_handle, pname, param);
}

// ---- Masks / Blending / Stencil / Rasterization ----------------------------

fn is_valid_face(face: u32) -> bool {
    return face == GL_FRONT || face == GL_BACK || face == GL_FRONT_AND_BACK;
}

fn clamp01(v: f32) -> f32 {
    if v < 0.0 { return 0.0; }
    if v > 1.0 { return 1.0; }
    return v;
}

fn color_mask(ctx: WebGlContext&, r: bool, g: bool, b: bool, a: bool) {
    guard context_ready(ctx) else { return; }
    ctx.color_mask_r = r;
    ctx.color_mask_g = g;
    ctx.color_mask_b = b;
    ctx.color_mask_a = a;
    native_color_mask(
        ctx.native_handle,
        if r { 1 } else { 0 },
        if g { 1 } else { 0 },
        if b { 1 } else { 0 },
        if a { 1 } else { 0 },
    );
}

fn depth_mask(ctx: WebGlContext&, flag: bool) {
    guard context_ready(ctx) else { return; }
    ctx.depth_mask = flag;
    native_depth_mask(ctx.native_handle, if flag { 1 } else { 0 });
}

fn stencil_mask(ctx: WebGlContext&, mask: u32) {
    guard context_ready(ctx) else { return; }
    ctx.stencil_mask_front = mask;
    ctx.stencil_mask_back = mask;
    native_stencil_mask(ctx.native_handle, mask);
}

fn stencil_mask_separate(ctx: WebGlContext&, face: u32, mask: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_face(face) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if face == GL_FRONT || face == GL_FRONT_AND_BACK { ctx.stencil_mask_front = mask; }
    if face == GL_BACK || face == GL_FRONT_AND_BACK { ctx.stencil_mask_back = mask; }
    native_stencil_mask_separate(ctx.native_handle, face, mask);
}

fn blend_color(ctx: WebGlContext&, r: f32, g: f32, b: f32, a: f32) {
    guard context_ready(ctx) else { return; }
    let clamp = !is_webgl2_context(ctx) && !ctx.ext_color_buffer_half_float && !ctx.ext_webgl_color_buffer_float;
    let cr = if clamp { clamp01(r) } else { r };
    let cg = if clamp { clamp01(g) } else { g };
    let cb = if clamp { clamp01(b) } else { b };
    let ca = if clamp { clamp01(a) } else { a };
    ctx.blend_color_r = cr;
    ctx.blend_color_g = cg;
    ctx.blend_color_b = cb;
    ctx.blend_color_a = ca;
    native_blend_color(ctx.native_handle, cr, cg, cb, ca);
}

fn blend_eq_supported(ctx: WebGlContext&, mode: u32) -> bool {
    guard is_valid_blend_equation(mode) else { return false; }
    if (mode == GL_MIN || mode == GL_MAX) && !is_webgl2_context(ctx) {
        return false;
    }
    return true;
}

fn blend_equation(ctx: WebGlContext&, mode: u32) {
    guard context_ready(ctx) else { return; }
    guard blend_eq_supported(ctx, mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.blend_eq_rgb = mode;
    ctx.blend_eq_alpha = mode;
    native_blend_equation(ctx.native_handle, mode);
}

fn blend_equation_separate(ctx: WebGlContext&, mode_rgb: u32, mode_alpha: u32) {
    guard context_ready(ctx) else { return; }
    guard blend_eq_supported(ctx, mode_rgb) && blend_eq_supported(ctx, mode_alpha) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.blend_eq_rgb = mode_rgb;
    ctx.blend_eq_alpha = mode_alpha;
    native_blend_equation_separate(ctx.native_handle, mode_rgb, mode_alpha);
}

fn blend_func_separate(
    ctx:       WebGlContext&,
    src_rgb:   u32,
    dst_rgb:   u32,
    src_alpha: u32,
    dst_alpha: u32,
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_blend_factor(src_rgb) && is_valid_blend_factor(dst_rgb) &&
        is_valid_blend_factor(src_alpha) && is_valid_blend_factor(dst_alpha) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.blend_src_rgb = src_rgb;
    ctx.blend_dst_rgb = dst_rgb;
    ctx.blend_src_alpha = src_alpha;
    ctx.blend_dst_alpha = dst_alpha;
    native_blend_func_separate(ctx.native_handle, src_rgb, dst_rgb, src_alpha, dst_alpha);
}

fn stencil_func(ctx: WebGlContext&, func: u32, ref_val: i32, mask: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_depth_func(func) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.stencil_func_front = func;
    ctx.stencil_ref_front = ref_val;
    ctx.stencil_value_mask_front = mask;
    ctx.stencil_func_back = func;
    ctx.stencil_ref_back = ref_val;
    ctx.stencil_value_mask_back = mask;
    native_stencil_func(ctx.native_handle, func, ref_val, mask);
}

fn stencil_func_separate(ctx: WebGlContext&, face: u32, func: u32, ref_val: i32, mask: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_face(face) && is_valid_depth_func(func) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if face == GL_FRONT || face == GL_FRONT_AND_BACK {
        ctx.stencil_func_front = func;
        ctx.stencil_ref_front = ref_val;
        ctx.stencil_value_mask_front = mask;
    }
    if face == GL_BACK || face == GL_FRONT_AND_BACK {
        ctx.stencil_func_back = func;
        ctx.stencil_ref_back = ref_val;
        ctx.stencil_value_mask_back = mask;
    }
    native_stencil_func_separate(ctx.native_handle, face, func, ref_val, mask);
}

fn stencil_op(ctx: WebGlContext&, fail: u32, zfail: u32, zpass: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_stencil_op(fail) && is_valid_stencil_op(zfail) && is_valid_stencil_op(zpass) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    ctx.stencil_fail_front = fail;
    ctx.stencil_zfail_front = zfail;
    ctx.stencil_zpass_front = zpass;
    ctx.stencil_fail_back = fail;
    ctx.stencil_zfail_back = zfail;
    ctx.stencil_zpass_back = zpass;
    native_stencil_op(ctx.native_handle, fail, zfail, zpass);
}

fn stencil_op_separate(ctx: WebGlContext&, face: u32, fail: u32, zfail: u32, zpass: u32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_face(face) && is_valid_stencil_op(fail) &&
        is_valid_stencil_op(zfail) && is_valid_stencil_op(zpass) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if face == GL_FRONT || face == GL_FRONT_AND_BACK {
        ctx.stencil_fail_front = fail;
        ctx.stencil_zfail_front = zfail;
        ctx.stencil_zpass_front = zpass;
    }
    if face == GL_BACK || face == GL_FRONT_AND_BACK {
        ctx.stencil_fail_back = fail;
        ctx.stencil_zfail_back = zfail;
        ctx.stencil_zpass_back = zpass;
    }
    native_stencil_op_separate(ctx.native_handle, face, fail, zfail, zpass);
}

fn depth_range(ctx: WebGlContext&, z_near: f32, z_far: f32) {
    guard context_ready(ctx) else { return; }
    let n = clamp01(z_near);
    let f = clamp01(z_far);
    guard n <= f else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.depth_near = n;
    ctx.depth_far = f;
    native_depth_range(ctx.native_handle, n, f);
}

fn line_width(ctx: WebGlContext&, width: f32) {
    guard context_ready(ctx) else { return; }
    guard width > 0.0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    ctx.line_width = width;
    native_line_width(ctx.native_handle, width);
}

fn polygon_offset(ctx: WebGlContext&, factor: f32, units: f32) {
    guard context_ready(ctx) else { return; }
    ctx.polygon_offset_factor = factor;
    ctx.polygon_offset_units = units;
    native_polygon_offset(ctx.native_handle, factor, units);
}

fn sample_coverage(ctx: WebGlContext&, value: f32, invert: bool) {
    guard context_ready(ctx) else { return; }
    let v = clamp01(value);
    ctx.sample_coverage_value = v;
    ctx.sample_coverage_invert = invert;
    native_sample_coverage(ctx.native_handle, v, if invert { 1 } else { 0 });
}

// ---- Shader & Program Operations -------------------------------------------

fn bind_attrib_location(ctx: WebGlContext&, prog: u32, index: u32, name: const u8[:]) {
    guard context_ready(ctx) else { return; }
    let pidx, pok = lookup_program(ctx, prog);
    guard pok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard name.len > 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if name.len >= 3 && name[0] == 'g' && name[1] == 'l' && name[2] == '_' {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_bind_attrib_location(ctx.native_handle, ctx.programs[pidx].native_id, index, name);
}

fn detach_shader(ctx: WebGlContext&, prog: u32, shader: u32) {
    guard context_ready(ctx) else { return; }
    let pidx, pok = lookup_program(ctx, prog);
    let sidx, sok = lookup_shader(ctx, shader);
    guard pok && sok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let p .= ctx.programs[pidx];
    let s .= ctx.shaders[sidx];
    if p.vertex_shader == shader {
        p.vertex_shader = 0;
    } else if p.fragment_shader == shader {
        p.fragment_shader = 0;
    } else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if s.attached_count > 0 { s.attached_count -= 1; }
    let finalize_sh = s.attached_count == 0 && s.delete_pending;
    native_detach_shader(ctx.native_handle, p.native_id, s.native_id);
    if finalize_sh {
        finalize_shader_slot(ctx, sidx);
    }
}

fn validate_program(ctx: WebGlContext&, prog: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let p .= ctx.programs[pidx];
    let res = native_validate_program(ctx.native_handle, p.native_id) != 0;
    p.validated = true;
    p.validate_ok = res;
    return res;
}

// ---- Remaining Uniforms (WebGL 1.0 + 2.0) ----------------------------------

fn check_uniform_target(ctx: WebGlContext&, loc: i32, require_gl2: bool) -> bool {
    guard context_ready(ctx) else { return false; }
    if require_gl2 {
        guard is_webgl2_context(ctx) else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return false;
        }
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    if loc == -1 { return false; }
    guard loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn check_uniform_slice(ctx: WebGlContext&, len: i64, stride: i64) -> bool {
    guard context_ready(ctx) else { return false; }
    guard len >= stride && (len % stride) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return true;
}

fn uniform2i(ctx: WebGlContext&, loc: i32, v0: i32, v1: i32) {
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform2i(ctx.native_handle, loc, v0, v1);
}

fn uniform3i(ctx: WebGlContext&, loc: i32, v0: i32, v1: i32, v2: i32) {
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform3i(ctx.native_handle, loc, v0, v1, v2);
}

fn uniform4i(ctx: WebGlContext&, loc: i32, v0: i32, v1: i32, v2: i32, v3: i32) {
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform4i(ctx.native_handle, loc, v0, v1, v2, v3);
}

fn uniform1iv(ctx: WebGlContext&, loc: i32, value: const i32[:]) {
    guard check_uniform_slice(ctx, value.len, 1) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_iv(ctx.native_handle, loc, 1, value);
}

fn uniform2iv(ctx: WebGlContext&, loc: i32, value: const i32[:]) {
    guard check_uniform_slice(ctx, value.len, 2) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_iv(ctx.native_handle, loc, 2, value);
}

fn uniform3iv(ctx: WebGlContext&, loc: i32, value: const i32[:]) {
    guard check_uniform_slice(ctx, value.len, 3) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_iv(ctx.native_handle, loc, 3, value);
}

fn uniform4iv(ctx: WebGlContext&, loc: i32, value: const i32[:]) {
    guard check_uniform_slice(ctx, value.len, 4) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_iv(ctx.native_handle, loc, 4, value);
}

fn uniform1fv(ctx: WebGlContext&, loc: i32, value: const f32[:]) {
    guard check_uniform_slice(ctx, value.len, 1) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_fv(ctx.native_handle, loc, 1, value);
}

fn uniform2fv(ctx: WebGlContext&, loc: i32, value: const f32[:]) {
    guard check_uniform_slice(ctx, value.len, 2) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_fv(ctx.native_handle, loc, 2, value);
}

fn uniform3fv(ctx: WebGlContext&, loc: i32, value: const f32[:]) {
    guard check_uniform_slice(ctx, value.len, 3) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_fv(ctx.native_handle, loc, 3, value);
}

fn uniform4fv(ctx: WebGlContext&, loc: i32, value: const f32[:]) {
    guard check_uniform_slice(ctx, value.len, 4) else { return; }
    guard check_uniform_target(ctx, loc, false) else { return; }
    native_uniform_fv(ctx.native_handle, loc, 4, value);
}

fn uniform1ui(ctx: WebGlContext&, loc: i32, v0: u32) {
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform1ui(ctx.native_handle, loc, v0);
}

fn uniform2ui(ctx: WebGlContext&, loc: i32, v0: u32, v1: u32) {
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform2ui(ctx.native_handle, loc, v0, v1);
}

fn uniform3ui(ctx: WebGlContext&, loc: i32, v0: u32, v1: u32, v2: u32) {
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform3ui(ctx.native_handle, loc, v0, v1, v2);
}

fn uniform4ui(ctx: WebGlContext&, loc: i32, v0: u32, v1: u32, v2: u32, v3: u32) {
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform4ui(ctx.native_handle, loc, v0, v1, v2, v3);
}

fn uniform1uiv(ctx: WebGlContext&, loc: i32, value: const u32[:]) {
    guard check_uniform_slice(ctx, value.len, 1) else { return; }
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform_uiv(ctx.native_handle, loc, 1, value);
}

fn uniform2uiv(ctx: WebGlContext&, loc: i32, value: const u32[:]) {
    guard check_uniform_slice(ctx, value.len, 2) else { return; }
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform_uiv(ctx.native_handle, loc, 2, value);
}

fn uniform3uiv(ctx: WebGlContext&, loc: i32, value: const u32[:]) {
    guard check_uniform_slice(ctx, value.len, 3) else { return; }
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform_uiv(ctx.native_handle, loc, 3, value);
}

fn uniform4uiv(ctx: WebGlContext&, loc: i32, value: const u32[:]) {
    guard check_uniform_slice(ctx, value.len, 4) else { return; }
    guard check_uniform_target(ctx, loc, true) else { return; }
    native_uniform_uiv(ctx.native_handle, loc, 4, value);
}

fn uniform_matrix_common(
    ctx:         WebGlContext&,
    loc:         i32,
    cols:        i32,
    rows:        i32,
    transpose:   bool,
    value:       const f32[:],
    require_gl2: bool,
) {
    guard context_ready(ctx) else { return; }
    if transpose && !is_webgl2_context(ctx) {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard check_uniform_slice(ctx, value.len, cols * rows) else { return; }
    guard check_uniform_target(ctx, loc, require_gl2) else { return; }
    native_uniform_matrix_fv(ctx.native_handle, loc, cols, rows, if transpose { 1 } else { 0 }, value);
}

fn uniform_matrix2fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 2, 2, transpose, value, false);
}

fn uniform_matrix3fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 3, 3, transpose, value, false);
}

fn uniform_matrix2x3fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 2, 3, transpose, value, true);
}

fn uniform_matrix3x2fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 3, 2, transpose, value, true);
}

fn uniform_matrix2x4fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 2, 4, transpose, value, true);
}

fn uniform_matrix4x2fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 4, 2, transpose, value, true);
}

fn uniform_matrix3x4fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 3, 4, transpose, value, true);
}

fn uniform_matrix4x3fv(ctx: WebGlContext&, loc: i32, transpose: bool, value: const f32[:]) {
    uniform_matrix_common(ctx, loc, 4, 3, transpose, value, true);
}

// ---- Generic Vertex Attributes (WebGL 1.0 + 2.0) ---------------------------

fn set_vertex_attrib4f_state(ctx: WebGlContext&, index: u32, x: f32, y: f32, z: f32, w: f32) {
    guard context_ready(ctx) else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let b = (index as i64) * 4;
    ctx.current_vertex_attrib_f[b + 0] = x;
    ctx.current_vertex_attrib_f[b + 1] = y;
    ctx.current_vertex_attrib_f[b + 2] = z;
    ctx.current_vertex_attrib_f[b + 3] = w;
    native_vertex_attrib4f(ctx.native_handle, index, x, y, z, w);
}

fn vertex_attrib1f(ctx: WebGlContext&, index: u32, x: f32) {
    set_vertex_attrib4f_state(ctx, index, x, 0.0, 0.0, 1.0);
}

fn vertex_attrib2f(ctx: WebGlContext&, index: u32, x: f32, y: f32) {
    set_vertex_attrib4f_state(ctx, index, x, y, 0.0, 1.0);
}

fn vertex_attrib3f(ctx: WebGlContext&, index: u32, x: f32, y: f32, z: f32) {
    set_vertex_attrib4f_state(ctx, index, x, y, z, 1.0);
}

fn vertex_attrib4f(ctx: WebGlContext&, index: u32, x: f32, y: f32, z: f32, w: f32) {
    set_vertex_attrib4f_state(ctx, index, x, y, z, w);
}

fn vertex_attrib1fv(ctx: WebGlContext&, index: u32, v: const f32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 1 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    set_vertex_attrib4f_state(ctx, index, v[0], 0.0, 0.0, 1.0);
}

fn vertex_attrib2fv(ctx: WebGlContext&, index: u32, v: const f32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 2 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    set_vertex_attrib4f_state(ctx, index, v[0], v[1], 0.0, 1.0);
}

fn vertex_attrib3fv(ctx: WebGlContext&, index: u32, v: const f32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 3 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    set_vertex_attrib4f_state(ctx, index, v[0], v[1], v[2], 1.0);
}

fn vertex_attrib4fv(ctx: WebGlContext&, index: u32, v: const f32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    set_vertex_attrib4f_state(ctx, index, v[0], v[1], v[2], v[3]);
}

fn vertex_attrib_i4i(ctx: WebGlContext&, index: u32, x: i32, y: i32, z: i32, w: i32) {
    guard context_ready(ctx) else { return; }
    guard is_webgl2_context(ctx) else { record_gl_error(ctx, GL_INVALID_OPERATION); return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    let b = (index as i64) * 4;
    ctx.current_vertex_attrib_i[b + 0] = x;
    ctx.current_vertex_attrib_i[b + 1] = y;
    ctx.current_vertex_attrib_i[b + 2] = z;
    ctx.current_vertex_attrib_i[b + 3] = w;
    native_vertex_attrib_i4i(ctx.native_handle, index, x, y, z, w);
}

fn vertex_attrib_i4iv(ctx: WebGlContext&, index: u32, v: const i32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    vertex_attrib_i4i(ctx, index, v[0], v[1], v[2], v[3]);
}

fn vertex_attrib_i4ui(ctx: WebGlContext&, index: u32, x: u32, y: u32, z: u32, w: u32) {
    guard context_ready(ctx) else { return; }
    guard is_webgl2_context(ctx) else { record_gl_error(ctx, GL_INVALID_OPERATION); return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    let b = (index as i64) * 4;
    ctx.current_vertex_attrib_u[b + 0] = x;
    ctx.current_vertex_attrib_u[b + 1] = y;
    ctx.current_vertex_attrib_u[b + 2] = z;
    ctx.current_vertex_attrib_u[b + 3] = w;
    native_vertex_attrib_i4ui(ctx.native_handle, index, x, y, z, w);
}

fn vertex_attrib_i4uiv(ctx: WebGlContext&, index: u32, v: const u32[:]) {
    guard context_ready(ctx) else { return; }
    guard v.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return; }
    vertex_attrib_i4ui(ctx, index, v[0], v[1], v[2], v[3]);
}

// ---- is* Object & Capability Queries ---------------------------------------

fn lookup_cap_state(ctx: WebGlContext&, cap: u32) -> bool, bool {
    if cap == GL_BLEND { return ctx.blend_enabled, true; }
    if cap == GL_DEPTH_TEST { return ctx.depth_test_enabled, true; }
    if cap == GL_STENCIL_TEST { return ctx.stencil_test_enabled, true; }
    if cap == GL_CULL_FACE { return ctx.cull_face_enabled, true; }
    if cap == GL_SCISSOR_TEST { return ctx.scissor_test_enabled, true; }
    if cap == GL_DITHER { return ctx.dither_enabled, true; }
    if cap == GL_POLYGON_OFFSET_FILL { return ctx.polygon_offset_fill_enabled, true; }
    if cap == GL_SAMPLE_ALPHA_TO_COVERAGE { return ctx.sample_alpha_to_coverage_enabled, true; }
    if cap == GL_SAMPLE_COVERAGE { return ctx.sample_coverage_enabled, true; }
    if cap == GL_RASTERIZER_DISCARD && is_webgl2_context(ctx) {
        return ctx.rasterizer_discard_enabled, true;
    }
    if cap == GL_PRIMITIVE_RESTART_FIXED_INDEX && is_webgl2_context(ctx) {
        return ctx.primitive_restart_fixed_index_enabled, true;
    }
    return false, false;
}

fn is_enabled(ctx: WebGlContext&, cap: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let val, ok = lookup_cap_state(ctx, cap);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    return val;
}

fn is_buffer(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_buffer(ctx, handle);
    return ok && ctx.buffers[idx].ever_bound;
}

fn is_framebuffer(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_fbo(ctx, handle);
    return ok && ctx.fbos[idx].ever_bound;
}

fn is_program(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_program(ctx, handle);
    return ok && !ctx.programs[idx].delete_pending;
}

fn is_renderbuffer(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_rbo(ctx, handle);
    return ok && ctx.rbos[idx].ever_bound;
}

fn is_shader(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_shader(ctx, handle);
    return ok && !ctx.shaders[idx].delete_pending;
}

fn is_texture(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_texture(ctx, handle);
    return ok && ctx.textures[idx].ever_bound;
}

fn is_vertex_array(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) else { return false; }
    guard is_webgl2_context(ctx) || ctx.ext_oes_vao else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let idx, ok = lookup_vao(ctx, handle);
    return ok && ctx.vaos[idx].ever_bound;
}

// ---- getParameter* Queries -------------------------------------------------

fn query_binding_param_gl2(ctx: WebGlContext&, pname: u32) -> i32, bool {
    guard is_webgl2_context(ctx) else { return 0, false; }
    let u = ctx.active_tex_unit as i64;
    if pname == GL_UNIFORM_BUFFER_BINDING { return ctx.bound_uniform_buffer as! i32, true; }
    if pname == GL_COPY_READ_BUFFER_BINDING { return ctx.bound_copy_read_buffer as! i32, true; }
    if pname == GL_COPY_WRITE_BUFFER_BINDING { return ctx.bound_copy_write_buffer as! i32, true; }
    if pname == GL_PIXEL_PACK_BUFFER_BINDING { return ctx.bound_pixel_pack_buffer as! i32, true; }
    if pname == GL_PIXEL_UNPACK_BUFFER_BINDING { return ctx.bound_pixel_unpack_buffer as! i32, true; }
    if pname == GL_TRANSFORM_FEEDBACK_BUFFER_BINDING { return ctx.bound_transform_feedback_buffer as! i32, true; }
    if pname == GL_READ_FRAMEBUFFER_BINDING { return ctx.bound_read_fbo as! i32, true; }
    if pname == GL_TEXTURE_BINDING_3D { return ctx.bound_tex_3d[u] as! i32, true; }
    if pname == GL_TEXTURE_BINDING_2D_ARRAY { return ctx.bound_tex_2d_array[u] as! i32, true; }
    if pname == GL_SAMPLER_BINDING { return ctx.bound_samplers[u] as! i32, true; }
    if pname == GL_TRANSFORM_FEEDBACK_BINDING { return ctx.bound_tfb as! i32, true; }
    return 0, false;
}

fn query_binding_param(ctx: WebGlContext&, pname: u32) -> i32, bool {
    let u = ctx.active_tex_unit as i64;
    if pname == GL_CURRENT_PROGRAM { return ctx.bound_program as! i32, true; }
    if pname == GL_ARRAY_BUFFER_BINDING { return ctx.bound_array_buffer as! i32, true; }
    if pname == GL_ELEMENT_ARRAY_BUFFER_BINDING { return current_element_array_buffer(ctx) as! i32, true; }
    if pname == GL_VERTEX_ARRAY_BINDING && (is_webgl2_context(ctx) || ctx.ext_oes_vao) {
        return ctx.bound_vao as! i32, true;
    }
    if pname == GL_FRAMEBUFFER_BINDING { return ctx.bound_draw_fbo as! i32, true; }
    if pname == GL_RENDERBUFFER_BINDING { return ctx.bound_rbo as! i32, true; }
    if pname == GL_TEXTURE_BINDING_2D { return ctx.bound_tex_2d[u] as! i32, true; }
    if pname == GL_TEXTURE_BINDING_CUBE_MAP { return ctx.bound_tex_cube[u] as! i32, true; }
    return query_binding_param_gl2(ctx, pname);
}

fn query_pipeline_param_i32(ctx: WebGlContext&, pname: u32) -> i32, bool {
    if pname == GL_ACTIVE_TEXTURE { return (GL_TEXTURE0 + ctx.active_tex_unit) as! i32, true; }
    if pname == GL_BLEND_SRC_RGB { return ctx.blend_src_rgb as! i32, true; }
    if pname == GL_BLEND_DST_RGB { return ctx.blend_dst_rgb as! i32, true; }
    if pname == GL_BLEND_SRC_ALPHA { return ctx.blend_src_alpha as! i32, true; }
    if pname == GL_BLEND_DST_ALPHA { return ctx.blend_dst_alpha as! i32, true; }
    if pname == GL_BLEND_EQUATION_RGB { return ctx.blend_eq_rgb as! i32, true; }
    if pname == GL_BLEND_EQUATION_ALPHA { return ctx.blend_eq_alpha as! i32, true; }
    if pname == GL_CULL_FACE_MODE { return ctx.cull_face_mode as! i32, true; }
    if pname == GL_FRONT_FACE { return ctx.front_face_mode as! i32, true; }
    if pname == GL_DEPTH_FUNC { return ctx.depth_func_mode as! i32, true; }
    if pname == GL_GENERATE_MIPMAP_HINT { return ctx.generate_mipmap_hint as! i32, true; }
    if pname == GL_FRAGMENT_SHADER_DERIVATIVE_HINT &&
        (is_webgl2_context(ctx) || ctx.ext_standard_derivatives) {
        return ctx.fragment_derivative_hint as! i32, true;
    }
    return 0, false;
}

fn query_stencil_and_store_i32(ctx: WebGlContext&, pname: u32) -> i32, bool {
    if pname == GL_STENCIL_CLEAR_VALUE { return ctx.clear_stencil, true; }
    if pname == GL_STENCIL_FUNC { return ctx.stencil_func_front as! i32, true; }
    if pname == GL_STENCIL_REF { return ctx.stencil_ref_front, true; }
    if pname == GL_STENCIL_VALUE_MASK { return ctx.stencil_value_mask_front as! i32, true; }
    if pname == GL_STENCIL_WRITEMASK { return ctx.stencil_mask_front as! i32, true; }
    if pname == GL_STENCIL_FAIL { return ctx.stencil_fail_front as! i32, true; }
    if pname == GL_STENCIL_PASS_DEPTH_FAIL { return ctx.stencil_zfail_front as! i32, true; }
    if pname == GL_STENCIL_PASS_DEPTH_PASS { return ctx.stencil_zpass_front as! i32, true; }
    if pname == GL_STENCIL_BACK_FUNC { return ctx.stencil_func_back as! i32, true; }
    if pname == GL_STENCIL_BACK_REF { return ctx.stencil_ref_back, true; }
    if pname == GL_STENCIL_BACK_VALUE_MASK { return ctx.stencil_value_mask_back as! i32, true; }
    if pname == GL_STENCIL_BACK_WRITEMASK { return ctx.stencil_mask_back as! i32, true; }
    if pname == GL_STENCIL_BACK_FAIL { return ctx.stencil_fail_back as! i32, true; }
    if pname == GL_STENCIL_BACK_PASS_DEPTH_FAIL { return ctx.stencil_zfail_back as! i32, true; }
    if pname == GL_STENCIL_BACK_PASS_DEPTH_PASS { return ctx.stencil_zpass_back as! i32, true; }
    return 0, false;
}

fn query_pixel_and_fb_i32(ctx: WebGlContext&, pname: u32) -> i32, bool {
    if pname == GL_PACK_ALIGNMENT { return ctx.pack_alignment, true; }
    if pname == GL_UNPACK_ALIGNMENT { return ctx.unpack_alignment, true; }
    if pname == GL_UNPACK_COLORSPACE_CONVERSION_WEBGL {
        return ctx.unpack_colorspace_conversion as! i32, true;
    }
    guard is_webgl2_context(ctx) else { return 0, false; }
    if pname == GL_PACK_ROW_LENGTH { return ctx.pack_row_length, true; }
    if pname == GL_PACK_SKIP_PIXELS { return ctx.pack_skip_pixels, true; }
    if pname == GL_PACK_SKIP_ROWS { return ctx.pack_skip_rows, true; }
    if pname == GL_UNPACK_ROW_LENGTH { return ctx.unpack_row_length, true; }
    if pname == GL_UNPACK_SKIP_PIXELS { return ctx.unpack_skip_pixels, true; }
    if pname == GL_UNPACK_SKIP_ROWS { return ctx.unpack_skip_rows, true; }
    if pname == GL_UNPACK_IMAGE_HEIGHT { return ctx.unpack_image_height, true; }
    if pname == GL_UNPACK_SKIP_IMAGES { return ctx.unpack_skip_images, true; }
    if pname == GL_READ_BUFFER {
        if ctx.bound_read_fbo != WEBGL_HANDLE_NONE {
            let fidx, ok = lookup_fbo(ctx, ctx.bound_read_fbo);
            if ok { return ctx.fbos[fidx].read_buffer as! i32, true; }
        }
        return ctx.read_buffer_mode as! i32, true;
    }
    if pname >= GL_DRAW_BUFFER0 && pname <= GL_DRAW_BUFFER15 {
        let di = (pname - GL_DRAW_BUFFER0) as i64;
        if ctx.bound_draw_fbo != WEBGL_HANDLE_NONE {
            let fidx, ok = lookup_fbo(ctx, ctx.bound_draw_fbo);
            if ok { return ctx.fbos[fidx].draw_buffers[di] as! i32, true; }
        }
        return ctx.draw_buffers[di] as! i32, true;
    }
    return 0, false;
}

fn query_sw_limit_core(ctx: WebGlContext&, pname: u32) -> i32, bool {
    if pname == GL_MAX_TEXTURE_SIZE || pname == GL_MAX_CUBE_MAP_TEXTURE_SIZE ||
        pname == GL_MAX_RENDERBUFFER_SIZE {
        return ctx.limits.max_viewport_width as! i32, true;
    }
    if pname == GL_MAX_VERTEX_ATTRIBS { return WEBGL_MAX_VERTEX_ATTRIBS as! i32, true; }
    if pname == GL_MAX_TEXTURE_IMAGE_UNITS || pname == GL_MAX_VERTEX_TEXTURE_IMAGE_UNITS { return 16, true; }
    if pname == GL_MAX_COMBINED_TEXTURE_IMAGE_UNITS { return WEBGL_MAX_TEX_UNITS as! i32, true; }
    if pname == GL_MAX_VERTEX_UNIFORM_VECTORS || pname == GL_MAX_FRAGMENT_UNIFORM_VECTORS { return 256, true; }
    if pname == GL_MAX_VARYING_VECTORS { return 15, true; }
    if pname == GL_SUBPIXEL_BITS { return 4, true; }
    if pname == GL_RED_BITS || pname == GL_GREEN_BITS || pname == GL_BLUE_BITS ||
        pname == GL_ALPHA_BITS || pname == GL_STENCIL_BITS { return 8, true; }
    if pname == GL_DEPTH_BITS { return 24, true; }
    if pname == GL_SAMPLE_BUFFERS || pname == GL_SAMPLES || pname == GL_NUM_COMPRESSED_TEXTURE_FORMATS {
        return 0, true;
    }
    if pname == GL_IMPLEMENTATION_COLOR_READ_FORMAT { return GL_RGBA as! i32, true; }
    if pname == GL_IMPLEMENTATION_COLOR_READ_TYPE { return GL_UNSIGNED_BYTE as! i32, true; }
    return 0, false;
}

fn query_sw_limit_gl2(pname: u32) -> i32, bool {
    if pname == GL_MAX_3D_TEXTURE_SIZE || pname == GL_MAX_ARRAY_TEXTURE_LAYERS { return 256, true; }
    if pname == GL_MAX_COLOR_ATTACHMENTS || pname == GL_MAX_DRAW_BUFFERS { return 8, true; }
    if pname == GL_MAX_SAMPLES { return 4, true; }
    if pname == GL_MAX_UNIFORM_BUFFER_BINDINGS { return WEBGL_MAX_INDEXED_BINDINGS as! i32, true; }
    if pname == GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT { return 256, true; }
    if pname == GL_MAX_VERTEX_UNIFORM_BLOCKS || pname == GL_MAX_FRAGMENT_UNIFORM_BLOCKS { return 12, true; }
    if pname == GL_MAX_COMBINED_UNIFORM_BLOCKS { return 24, true; }
    if pname == GL_MAX_UNIFORM_BLOCK_SIZE { return 16384, true; }
    if pname == GL_MAX_VERTEX_UNIFORM_COMPONENTS || pname == GL_MAX_FRAGMENT_UNIFORM_COMPONENTS { return 1024, true; }
    if pname == GL_MAX_VARYING_COMPONENTS { return 60, true; }
    if pname == GL_MAX_VERTEX_OUTPUT_COMPONENTS || pname == GL_MAX_FRAGMENT_INPUT_COMPONENTS { return 64, true; }
    if pname == GL_MAX_ELEMENTS_VERTICES || pname == GL_MAX_ELEMENTS_INDICES { return 65536, true; }
    if pname == GL_MIN_PROGRAM_TEXEL_OFFSET { return -8, true; }
    if pname == GL_MAX_PROGRAM_TEXEL_OFFSET { return 7, true; }
    if pname == GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS { return 4, true; }
    if pname == GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS { return 4, true; }
    if pname == GL_MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS { return 64, true; }
    return 0, false;
}

fn query_ext_param_i32(ctx: WebGlContext&, pname: u32) -> i32, bool {
    if pname == GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT {
        guard ctx.ext_anisotropic else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0, true;
        }
        var tmp: i32[1] = [16];
        let _ = native_get_integerv(ctx.native_handle, pname, tmp[..]);
        return tmp[0], true;
    }
    if pname == GL_GPU_DISJOINT_EXT {
        guard is_webgl2_context(ctx) && ctx.ext_disjoint_timer_query else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0, true;
        }
        var tmp: i32[1] = [0];
        let _ = native_get_integerv(ctx.native_handle, pname, tmp[..]);
        return tmp[0], true;
    }
    return 0, false;
}

fn get_parameter_i32(ctx: WebGlContext&, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    let v0, ok0 = query_binding_param(ctx, pname);
    if ok0 { return v0; }
    let v1, ok1 = query_pipeline_param_i32(ctx, pname);
    if ok1 { return v1; }
    let v2, ok2 = query_stencil_and_store_i32(ctx, pname);
    if ok2 { return v2; }
    let v3, ok3 = query_pixel_and_fb_i32(ctx, pname);
    if ok3 { return v3; }
    let v4, ok4 = query_ext_param_i32(ctx, pname);
    if ok4 { return v4; }

    let sw_v, sw_ok = query_sw_limit_core(ctx, pname);
    let gl2_v, gl2_ok = query_sw_limit_gl2(pname);
    guard sw_ok || (gl2_ok && is_webgl2_context(ctx)) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    if ctx.bound_draw_fbo == WEBGL_HANDLE_NONE {
        if pname == GL_STENCIL_BITS && !ctx.attrs.stencil { return 0; }
        if pname == GL_DEPTH_BITS && !ctx.attrs.depth { return 0; }
        if pname == GL_ALPHA_BITS && !ctx.attrs.alpha { return 0; }
    }
    var tmp: i32[1] = [0];
    if native_get_integerv(ctx.native_handle, pname, tmp[..]) > 0 {
        return tmp[0];
    }
    return if sw_ok { sw_v } else { gl2_v };
}

fn get_parameter_i64(ctx: WebGlContext&, pname: u32) -> i64 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    if pname == GL_TIMESTAMP_EXT {
        guard is_webgl2_context(ctx) && ctx.ext_disjoint_timer_query else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        var tmp: i64[1] = [0];
        if native_get_integer64v(ctx.native_handle, pname, tmp[..]) > 0 {
            return tmp[0];
        }
        return 0;
    }
    if pname == GL_MAX_ELEMENT_INDEX || pname == GL_MAX_UNIFORM_BLOCK_SIZE ||
        pname == GL_MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS ||
        pname == GL_MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS ||
        pname == GL_MAX_SERVER_WAIT_TIMEOUT || pname == GL_MAX_CLIENT_WAIT_TIMEOUT_WEBGL {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        if pname == GL_MAX_CLIENT_WAIT_TIMEOUT_WEBGL {
            return WEBGL2_MAX_CLIENT_WAIT_TIMEOUT_NS as! i64;
        }
        var tmp: i64[1] = [0];
        if native_get_integer64v(ctx.native_handle, pname, tmp[..]) > 0 {
            return tmp[0];
        }
        if pname == GL_MAX_ELEMENT_INDEX { return 0xFFFFFFFF; }
        if pname == GL_MAX_UNIFORM_BLOCK_SIZE { return 16384; }
        if pname == GL_MAX_SERVER_WAIT_TIMEOUT { return 1000000000; }
        return 50176;
    }
    return get_parameter_i32(ctx, pname);
}

fn get_parameter_f32(ctx: WebGlContext&, pname: u32) -> f32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0.0; }
    if pname == GL_DEPTH_CLEAR_VALUE { return ctx.clear_depth; }
    if pname == GL_LINE_WIDTH { return ctx.line_width; }
    if pname == GL_POLYGON_OFFSET_FACTOR { return ctx.polygon_offset_factor; }
    if pname == GL_POLYGON_OFFSET_UNITS { return ctx.polygon_offset_units; }
    if pname == GL_SAMPLE_COVERAGE_VALUE { return ctx.sample_coverage_value; }
    if pname == GL_MAX_TEXTURE_LOD_BIAS {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0.0;
        }
        var tmp: f32[1] = [2.0];
        let _ = native_get_floatv(ctx.native_handle, pname, tmp[..]);
        return tmp[0];
    }
    if pname == GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT {
        guard ctx.ext_anisotropic else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0.0;
        }
        var tmp: f32[1] = [16.0];
        let _ = native_get_floatv(ctx.native_handle, pname, tmp[..]);
        return tmp[0];
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0.0;
}

fn get_parameter_bool(ctx: WebGlContext&, pname: u32) -> bool {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return false; }
    let cap_v, cap_ok = lookup_cap_state(ctx, pname);
    if cap_ok { return cap_v; }
    if pname == GL_DEPTH_WRITEMASK { return ctx.depth_mask; }
    if pname == GL_SAMPLE_COVERAGE_INVERT { return ctx.sample_coverage_invert; }
    if pname == GL_UNPACK_FLIP_Y_WEBGL { return ctx.unpack_flip_y; }
    if pname == GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL { return ctx.unpack_premultiply_alpha; }
    if pname == GL_SHADER_COMPILER { return true; }
    if pname == GL_GPU_DISJOINT_EXT {
        guard is_webgl2_context(ctx) && ctx.ext_disjoint_timer_query else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return false;
        }
        var tmp: i32[1] = [0];
        let _ = native_get_integerv(ctx.native_handle, pname, tmp[..]);
        return tmp[0] != 0;
    }
    if pname == GL_TRANSFORM_FEEDBACK_ACTIVE || pname == GL_TRANSFORM_FEEDBACK_PAUSED {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return false;
        }
        if ctx.bound_tfb != WEBGL_HANDLE_NONE {
            let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
            if tok {
                return if pname == GL_TRANSFORM_FEEDBACK_ACTIVE {
                    ctx.tfbs[tidx].active
                } else {
                    ctx.tfbs[tidx].paused
                };
            }
            return false;
        }
        return if pname == GL_TRANSFORM_FEEDBACK_ACTIVE {
            ctx.default_tfb_active
        } else {
            ctx.default_tfb_paused
        };
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return false;
}

fn get_parameter_str(ctx: WebGlContext&, pname: u32, out: u8[>..]&) -> bool {
    ctx.last_query_ok = true;
    if out.len > 0 { out.clear(); }
    guard context_ready(ctx) else { ctx.last_query_ok = false; return false; }
    if pname == GL_UNMASKED_VENDOR_WEBGL || pname == GL_UNMASKED_RENDERER_WEBGL {
        guard ctx.ext_debug_renderer_info else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return false;
        }
    } else {
        guard pname == GL_VENDOR || pname == GL_RENDERER || pname == GL_VERSION ||
            pname == GL_SHADING_LANGUAGE_VERSION else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return false;
        }
    }
    var buf: u8[512] = [0; 512];
    let n = native_get_string(ctx.native_handle, pname, buf[..]);
    if n > 0 && n <= 512 {
        out.append(buf[0..n]);
    }
    return true;
}

fn get_parameter_iv(ctx: WebGlContext&, pname: u32, out: i32[:]) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    if pname == GL_VIEWPORT {
        guard out.len >= 4 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.viewport_x;
        out[1] = ctx.viewport_y;
        out[2] = ctx.viewport_w;
        out[3] = ctx.viewport_h;
        return 4;
    }
    if pname == GL_SCISSOR_BOX {
        guard out.len >= 4 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.scissor_x;
        out[1] = ctx.scissor_y;
        out[2] = ctx.scissor_w;
        out[3] = ctx.scissor_h;
        return 4;
    }
    if pname == GL_MAX_VIEWPORT_DIMS {
        guard out.len >= 2 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.limits.max_viewport_width as! i32;
        out[1] = ctx.limits.max_viewport_height as! i32;
        return 2;
    }
    if pname == GL_COLOR_WRITEMASK {
        guard out.len >= 4 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = if ctx.color_mask_r { 1 } else { 0 };
        out[1] = if ctx.color_mask_g { 1 } else { 0 };
        out[2] = if ctx.color_mask_b { 1 } else { 0 };
        out[3] = if ctx.color_mask_a { 1 } else { 0 };
        return 4;
    }
    if pname == GL_COMPRESSED_TEXTURE_FORMATS {
        return 0;
    }
    guard out.len >= 1 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
    let v = get_parameter_i32(ctx, pname);
    if !ctx.last_query_ok { return 0; }
    out[0] = v;
    return 1;
}

fn get_parameter_fv(ctx: WebGlContext&, pname: u32, out: f32[:]) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    if pname == GL_COLOR_CLEAR_VALUE {
        guard out.len >= 4 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.clear_r;
        out[1] = ctx.clear_g;
        out[2] = ctx.clear_b;
        out[3] = ctx.clear_a;
        return 4;
    }
    if pname == GL_BLEND_COLOR {
        guard out.len >= 4 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.blend_color_r;
        out[1] = ctx.blend_color_g;
        out[2] = ctx.blend_color_b;
        out[3] = ctx.blend_color_a;
        return 4;
    }
    if pname == GL_DEPTH_RANGE {
        guard out.len >= 2 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        out[0] = ctx.depth_near;
        out[1] = ctx.depth_far;
        return 2;
    }
    if pname == GL_ALIASED_POINT_SIZE_RANGE || pname == GL_ALIASED_LINE_WIDTH_RANGE {
        guard out.len >= 2 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
        let _ = native_get_floatv(ctx.native_handle, pname, out[0..2]);
        return 2;
    }
    guard out.len >= 1 else { ctx.last_query_ok = false; record_gl_error(ctx, GL_INVALID_VALUE); return 0; }
    let v = get_parameter_f32(ctx, pname);
    if !ctx.last_query_ok { return 0; }
    out[0] = v;
    return 1;
}

// ---- Object Parameter & Introspection Queries ------------------------------

fn get_buffer_parameter(ctx: WebGlContext&, target: u32, pname: u32) -> i64 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard is_valid_buffer_target_for_ctx(ctx, target) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let bh = bound_buffer_for_target(ctx, target);
    let idx, ok = lookup_buffer(ctx, bh);
    guard ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    if pname == GL_BUFFER_SIZE { return ctx.buffers[idx].byte_len as! i64; }
    if pname == GL_BUFFER_USAGE { return ctx.buffers[idx].usage; }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn fbo_attachment_info(fbo: FboSlot&, attachment: u32) -> u32, bool {
    if attachment >= GL_COLOR_ATTACHMENT0 && attachment <= GL_COLOR_ATTACHMENT15 {
        let ci = (attachment - GL_COLOR_ATTACHMENT0) as i64;
        return fbo.color_attachments[ci], fbo.color_is_rbo[ci];
    }
    if attachment == GL_DEPTH_ATTACHMENT {
        if fbo.depth_rbo != WEBGL_HANDLE_NONE { return fbo.depth_rbo, fbo.depth_is_rbo; }
        if fbo.depth_stencil_rbo != WEBGL_HANDLE_NONE {
            return fbo.depth_stencil_rbo, fbo.depth_stencil_is_rbo;
        }
        return WEBGL_HANDLE_NONE, false;
    }
    if attachment == GL_STENCIL_ATTACHMENT {
        if fbo.stencil_rbo != WEBGL_HANDLE_NONE { return fbo.stencil_rbo, fbo.stencil_is_rbo; }
        if fbo.depth_stencil_rbo != WEBGL_HANDLE_NONE {
            return fbo.depth_stencil_rbo, fbo.depth_stencil_is_rbo;
        }
        return WEBGL_HANDLE_NONE, false;
    }
    if attachment == GL_DEPTH_STENCIL_ATTACHMENT {
        if fbo.depth_stencil_rbo != WEBGL_HANDLE_NONE {
            return fbo.depth_stencil_rbo, fbo.depth_stencil_is_rbo;
        }
        if fbo.depth_rbo != WEBGL_HANDLE_NONE &&
            fbo.depth_rbo == fbo.stencil_rbo &&
            fbo.depth_is_rbo == fbo.stencil_is_rbo {
            return fbo.depth_rbo, fbo.depth_is_rbo;
        }
        return WEBGL_HANDLE_NONE, false;
    }
    return WEBGL_HANDLE_NONE, false;
}

fn fbo_depth_stencil_mismatch(fbo: FboSlot&) -> bool {
    if fbo.depth_stencil_rbo != WEBGL_HANDLE_NONE { return false; }
    if fbo.depth_rbo == WEBGL_HANDLE_NONE && fbo.stencil_rbo == WEBGL_HANDLE_NONE {
        return false;
    }
    return fbo.depth_rbo != fbo.stencil_rbo || fbo.depth_is_rbo != fbo.stencil_is_rbo;
}

fn is_valid_fbo_attachment_pname(ctx: WebGlContext&, pname: u32) -> bool {
    if pname == GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE {
        return true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE {
        return is_webgl2_context(ctx) ||
            ctx.ext_webgl_color_buffer_float ||
            ctx.ext_color_buffer_half_float;
    }
    if !is_webgl2_context(ctx) { return false; }
    return pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_RED_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_GREEN_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_BLUE_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE;
}

fn is_texture_only_attachment_pname(pname: u32) -> bool {
    return pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER;
}

fn sw_fbo_attachment_detail(attachment: u32, pname: u32) -> i32, bool {
    if pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER {
        return 0, true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING { return GL_LINEAR as! i32, true; }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE { return GL_UNSIGNED_NORMALIZED as! i32, true; }
    let is_color = attachment >= GL_COLOR_ATTACHMENT0 && attachment <= GL_COLOR_ATTACHMENT15;
    if pname == GL_FRAMEBUFFER_ATTACHMENT_RED_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_GREEN_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_BLUE_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE {
        return if is_color { 8 } else { 0 }, true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE {
        return if attachment == GL_DEPTH_ATTACHMENT || attachment == GL_DEPTH_STENCIL_ATTACHMENT { 24 } else { 0 }, true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE {
        return if attachment == GL_STENCIL_ATTACHMENT || attachment == GL_DEPTH_STENCIL_ATTACHMENT { 8 } else { 0 }, true;
    }
    return 0, false;
}

fn sw_default_fbo_attachment_detail(attachment: u32, pname: u32) -> i32, bool {
    if pname == GL_FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING { return GL_LINEAR as! i32, true; }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE { return GL_UNSIGNED_NORMALIZED as! i32, true; }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_RED_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_GREEN_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_BLUE_SIZE ||
        pname == GL_FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE {
        return if attachment == GL_BACK { 8 } else { 0 }, true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE {
        return if attachment == GL_DEPTH { 24 } else { 0 }, true;
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE {
        return if attachment == GL_STENCIL { 8 } else { 0 }, true;
    }
    return 0, false;
}

fn default_fbo_attachment_exists(ctx: WebGlContext&, attachment: u32) -> bool {
    if attachment == GL_BACK { return true; }
    if attachment == GL_DEPTH { return ctx.attrs.depth; }
    if attachment == GL_STENCIL { return ctx.attrs.stencil; }
    return false;
}

fn get_default_fbo_attachment_param(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    pname:      u32,
) -> i32 {
    guard is_webgl2_context(ctx) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    guard attachment == GL_BACK || attachment == GL_DEPTH || attachment == GL_STENCIL else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let exists = default_fbo_attachment_exists(ctx, attachment);
    if pname == GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE {
        return if exists { GL_FRAMEBUFFER_DEFAULT as! i32 } else { GL_NONE as! i32 };
    }
    let def_v, def_ok = sw_default_fbo_attachment_detail(attachment, pname);
    guard def_ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    guard exists else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    if ctx.active_backend != WebGlActiveBackend.SoftwareNull {
        return native_get_framebuffer_attachment_param(ctx.native_handle, target, attachment, pname);
    }
    return def_v;
}

fn get_framebuffer_attachment_parameter(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    pname:      u32,
) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard is_valid_fbo_target_for_ctx(ctx, target) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let fbo_h = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    if fbo_h == WEBGL_HANDLE_NONE {
        return get_default_fbo_attachment_param(ctx, target, attachment, pname);
    }
    guard is_valid_fbo_attachment_for_ctx(ctx, attachment) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    if !is_webgl2_context(ctx) && !is_valid_fbo_attachment_pname(ctx, pname) {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let fidx, fok = lookup_fbo(ctx, fbo_h);
    guard fok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    if attachment == GL_DEPTH_STENCIL_ATTACHMENT && fbo_depth_stencil_mismatch(ctx.fbos[fidx]) {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    let att_h, is_rbo = fbo_attachment_info(ctx.fbos[fidx], attachment);
    if pname == GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE {
        if att_h == WEBGL_HANDLE_NONE { return GL_NONE as! i32; }
        return if is_rbo { GL_RENDERBUFFER as! i32 } else { GL_TEXTURE as! i32 };
    }
    if pname == GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME {
        return att_h as! i32;
    }
    guard att_h != WEBGL_HANDLE_NONE else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    guard is_valid_fbo_attachment_pname(ctx, pname) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    if attachment == GL_DEPTH_STENCIL_ATTACHMENT &&
        pname == GL_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    if is_rbo && is_texture_only_attachment_pname(pname) {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let sw_v, sw_ok = sw_fbo_attachment_detail(attachment, pname);
    guard sw_ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    if ctx.active_backend != WebGlActiveBackend.SoftwareNull {
        return native_get_framebuffer_attachment_param(ctx.native_handle, target, attachment, pname);
    }
    return sw_v;
}

fn rbo_format_channel_bits(fmt: u32, pname: u32) -> i32 {
    if pname == GL_RENDERBUFFER_DEPTH_SIZE {
        if fmt == GL_DEPTH_COMPONENT16 { return 16; }
        if fmt == GL_DEPTH_COMPONENT24 || fmt == GL_DEPTH24_STENCIL8 || fmt == GL_DEPTH_STENCIL {
            return 24;
        }
        if fmt == GL_DEPTH_COMPONENT32F || fmt == GL_DEPTH32F_STENCIL8 { return 32; }
        return 0;
    }
    if pname == GL_RENDERBUFFER_STENCIL_SIZE {
        if fmt == GL_STENCIL_INDEX8 || fmt == GL_DEPTH24_STENCIL8 ||
            fmt == GL_DEPTH32F_STENCIL8 || fmt == GL_DEPTH_STENCIL {
            return 8;
        }
        return 0;
    }
    if fmt == GL_RGBA4 { return 4; }
    if fmt == GL_RGB565 { return if pname == GL_RENDERBUFFER_ALPHA_SIZE { 0 } else if pname == GL_RENDERBUFFER_GREEN_SIZE { 6 } else { 5 }; }
    if fmt == GL_RGB5_A1 { return if pname == GL_RENDERBUFFER_ALPHA_SIZE { 1 } else { 5 }; }
    if fmt == GL_RGBA8 || fmt == GL_SRGB8_ALPHA8 { return 8; }
    if fmt == GL_RGB8 { return if pname == GL_RENDERBUFFER_ALPHA_SIZE { 0 } else { 8 }; }
    if fmt == GL_RGB10_A2 { return if pname == GL_RENDERBUFFER_ALPHA_SIZE { 2 } else { 10 }; }
    return 0;
}

fn get_renderbuffer_parameter(ctx: WebGlContext&, target: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard target == GL_RENDERBUFFER else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let idx, ok = lookup_rbo(ctx, ctx.bound_rbo);
    guard ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    let r .= ctx.rbos[idx];
    if pname == GL_RENDERBUFFER_WIDTH { return r.width as! i32; }
    if pname == GL_RENDERBUFFER_HEIGHT { return r.height as! i32; }
    if pname == GL_RENDERBUFFER_INTERNAL_FORMAT { return r.internal_format as! i32; }
    if pname == GL_RENDERBUFFER_SAMPLES {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return r.samples as! i32;
    }
    if pname == GL_RENDERBUFFER_RED_SIZE || pname == GL_RENDERBUFFER_GREEN_SIZE ||
        pname == GL_RENDERBUFFER_BLUE_SIZE || pname == GL_RENDERBUFFER_ALPHA_SIZE ||
        pname == GL_RENDERBUFFER_DEPTH_SIZE || pname == GL_RENDERBUFFER_STENCIL_SIZE {
        return rbo_format_channel_bits(r.internal_format, pname);
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn get_tex_parameter_i32(ctx: WebGlContext&, target: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard is_valid_texture_target_for_ctx(ctx, target) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    let t .= ctx.textures[idx];
    if pname == GL_TEXTURE_MIN_FILTER { return t.min_filter as! i32; }
    if pname == GL_TEXTURE_MAG_FILTER { return t.mag_filter as! i32; }
    if pname == GL_TEXTURE_WRAP_S { return t.wrap_s as! i32; }
    if pname == GL_TEXTURE_WRAP_T { return t.wrap_t as! i32; }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard ctx.ext_anisotropic else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return t.max_anisotropy as! i32;
    }
    if is_webgl2_context(ctx) {
        if pname == GL_TEXTURE_WRAP_R { return t.wrap_r as! i32; }
        if pname == GL_TEXTURE_BASE_LEVEL { return t.base_level; }
        if pname == GL_TEXTURE_MAX_LEVEL { return t.max_level; }
        if pname == GL_TEXTURE_COMPARE_MODE { return t.compare_mode as! i32; }
        if pname == GL_TEXTURE_COMPARE_FUNC { return t.compare_func as! i32; }
        if pname == GL_TEXTURE_IMMUTABLE_FORMAT { return if t.immutable { 1 } else { 0 }; }
        if pname == GL_TEXTURE_IMMUTABLE_LEVELS { return t.levels as! i32; }
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn get_tex_parameter_f32(ctx: WebGlContext&, target: u32, pname: u32) -> f32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0.0; }
    guard is_valid_texture_target_for_ctx(ctx, target) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0.0;
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0.0;
    }
    if is_webgl2_context(ctx) {
        if pname == GL_TEXTURE_MIN_LOD { return ctx.textures[idx].min_lod; }
        if pname == GL_TEXTURE_MAX_LOD { return ctx.textures[idx].max_lod; }
    }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard ctx.ext_anisotropic else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0.0;
        }
        return ctx.textures[idx].max_anisotropy;
    }
    return get_tex_parameter_i32(ctx, target, pname);
}

fn get_shader_parameter(ctx: WebGlContext&, shader: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    let idx, ok = lookup_shader(ctx, shader);
    guard ok else {
        ctx.last_query_ok = false;
        let code = if is_same_ctx_deleted_handle(shader, ctx.shaders.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return 0;
    }
    let s .= ctx.shaders[idx];
    if pname == GL_SHADER_TYPE { return s.shader_type as! i32; }
    if pname == GL_DELETE_STATUS { return if s.delete_pending { 1 } else { 0 }; }
    if pname == GL_COMPILE_STATUS { return if s.compile_ok { 1 } else { 0 }; }
    if pname == GL_COMPLETION_STATUS_KHR {
        guard ctx.ext_parallel_shader_compile else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return native_get_shader_iv(ctx.native_handle, s.native_id, pname);
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn get_shader_precision_format(
    ctx:            WebGlContext&,
    shader_type:    u32,
    precision_type: u32,
    out_range_min:  i32&,
    out_range_max:  i32&,
    out_precision:  i32&,
) -> bool {
    guard context_ready(ctx) else { return false; }
    guard shader_type == GL_VERTEX_SHADER || shader_type == GL_FRAGMENT_SHADER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard precision_type >= GL_LOW_FLOAT && precision_type <= GL_HIGH_INT else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    return native_get_shader_precision_format(
        ctx.native_handle,
        shader_type,
        precision_type,
        out_range_min,
        out_range_max,
        out_precision,
    ) != 0;
}

fn get_shader_source(ctx: WebGlContext&, shader: u32, out: u8[>..]&) -> bool {
    if out.len > 0 { out.clear(); }
    guard context_ready(ctx) else { return false; }
    let idx, ok = lookup_shader(ctx, shader);
    guard ok else {
        let code = if is_same_ctx_deleted_handle(shader, ctx.shaders.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return false;
    }
    let nid = ctx.shaders[idx].native_id;
    var buf:    u8[4096] = [0; 4096];
    var offset: i64      = 0;
    for _ in 0..64 {
        let n = native_get_shader_source_chunk(ctx.native_handle, nid, offset as! u32, buf[..]);
        if n <= 0 { break; }
        let clamped = if n > 4096 { 4096 } else { n };
        out.append(buf[0..clamped]);
        offset += clamped;
        if clamped < 4096 { break; }
    }
    return true;
}

fn get_program_parameter(ctx: WebGlContext&, prog: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        ctx.last_query_ok = false;
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return 0;
    }
    let p .= ctx.programs[pidx];
    if pname == GL_DELETE_STATUS { return if p.delete_pending { 1 } else { 0 }; }
    if pname == GL_LINK_STATUS { return if p.link_ok { 1 } else { 0 }; }
    if pname == GL_VALIDATE_STATUS { return if p.validate_ok { 1 } else { 0 }; }
    if pname == GL_ATTACHED_SHADERS {
        var n: i32 = 0;
        if p.vertex_shader != 0 { n += 1; }
        if p.fragment_shader != 0 { n += 1; }
        return n;
    }
    if pname == GL_ACTIVE_ATTRIBUTES || pname == GL_ACTIVE_UNIFORMS {
        return native_get_program_iv(ctx.native_handle, p.native_id, pname);
    }
    if pname == GL_ACTIVE_UNIFORM_BLOCKS {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return native_get_program_iv(ctx.native_handle, p.native_id, pname);
    }
    if pname == GL_TRANSFORM_FEEDBACK_BUFFER_MODE || pname == GL_TRANSFORM_FEEDBACK_VARYINGS {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        if ctx.active_backend != WebGlActiveBackend.SoftwareNull {
            return native_get_program_iv(ctx.native_handle, p.native_id, pname);
        }
        return if pname == GL_TRANSFORM_FEEDBACK_BUFFER_MODE {
            p.tf_buffer_mode as! i32
        } else {
            p.tf_varying_count as! i32
        };
    }
    if pname == GL_COMPLETION_STATUS_KHR {
        guard ctx.ext_parallel_shader_compile else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return native_get_program_iv(ctx.native_handle, p.native_id, pname);
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn get_attached_shaders(ctx: WebGlContext&, prog: u32, out: u32[:]) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    let pidx, ok = lookup_program(ctx, prog);
    guard ok else {
        ctx.last_query_ok = false;
        let code = if is_same_ctx_deleted_handle(prog, ctx.programs.len) {
            GL_INVALID_VALUE
        } else {
            GL_INVALID_OPERATION
        };
        record_gl_error(ctx, code);
        return 0;
    }
    let p .= ctx.programs[pidx];
    var count: i64 = 0;
    if p.vertex_shader != 0 && count < out.len {
        out[count] = p.vertex_shader;
        count += 1;
    }
    if p.fragment_shader != 0 && count < out.len {
        out[count] = p.fragment_shader;
        count += 1;
    }
    return count as! i32;
}

fn get_active_attrib(
    ctx:      WebGlContext&,
    prog:     u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    out_name: u8[>..]&,
) -> bool {
    if out_name.len > 0 { out_name.clear(); }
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
    var buf: u8[256] = [0; 256];
    let n = native_get_active_attrib(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        index,
        out_size,
        out_type,
        buf[..],
    );
    guard n >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if n > 0 && n <= 256 { out_name.append(buf[0..n]); }
    return true;
}

fn get_active_uniform(
    ctx:      WebGlContext&,
    prog:     u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    out_name: u8[>..]&,
) -> bool {
    if out_name.len > 0 { out_name.clear(); }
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
    var buf: u8[256] = [0; 256];
    let n = native_get_active_uniform(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        index,
        out_size,
        out_type,
        buf[..],
    );
    guard n >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if n > 0 && n <= 256 { out_name.append(buf[0..n]); }
    return true;
}

fn get_uniform_fv(ctx: WebGlContext&, prog: u32, loc: i32, out: f32[:]) -> bool {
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
    guard ctx.programs[pidx].link_ok && loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard out.len > 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return native_get_uniform_fv(ctx.native_handle, ctx.programs[pidx].native_id, loc, out) != 0;
}

fn get_uniform_iv(ctx: WebGlContext&, prog: u32, loc: i32, out: i32[:]) -> bool {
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
    guard ctx.programs[pidx].link_ok && loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard out.len > 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return native_get_uniform_iv(ctx.native_handle, ctx.programs[pidx].native_id, loc, out) != 0;
}

fn get_uniform_uiv(ctx: WebGlContext&, prog: u32, loc: i32, out: u32[:]) -> bool {
    guard context_ready(ctx) else { return false; }
    guard is_webgl2_context(ctx) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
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
    guard ctx.programs[pidx].link_ok && loc >= 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard out.len > 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return native_get_uniform_uiv(ctx.native_handle, ctx.programs[pidx].native_id, loc, out) != 0;
}

// ---- Vertex Attribute Queries ----------------------------------------------

fn read_attrib_field_i32(ctx: WebGlContext&, a: VertexAttribState&, pname: u32) -> i32 {
    if pname == GL_VERTEX_ATTRIB_ARRAY_BUFFER_BINDING {
        if a.buffer == WEBGL_HANDLE_NONE { return 0; }
        let _, ok = lookup_buffer_retained(ctx, a.buffer);
        return if ok { a.buffer as! i32 } else { 0 };
    }
    if pname == GL_VERTEX_ATTRIB_ARRAY_ENABLED { return if a.enabled { 1 } else { 0 }; }
    if pname == GL_VERTEX_ATTRIB_ARRAY_SIZE { return a.size; }
    if pname == GL_VERTEX_ATTRIB_ARRAY_STRIDE { return a.stride; }
    if pname == GL_VERTEX_ATTRIB_ARRAY_TYPE { return a.data_type as! i32; }
    if pname == GL_VERTEX_ATTRIB_ARRAY_NORMALIZED { return if a.normalized { 1 } else { 0 }; }
    if pname == GL_VERTEX_ATTRIB_ARRAY_INTEGER {
        guard is_webgl2_context(ctx) else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return if a.integer { 1 } else { 0 };
    }
    if pname == GL_VERTEX_ATTRIB_ARRAY_DIVISOR {
        guard is_webgl2_context(ctx) || ctx.ext_instanced_arrays else {
            ctx.last_query_ok = false;
            record_gl_error(ctx, GL_INVALID_ENUM);
            return 0;
        }
        return a.divisor as! i32;
    }
    ctx.last_query_ok = false;
    record_gl_error(ctx, GL_INVALID_ENUM);
    return 0;
}

fn get_vertex_attrib_i32(ctx: WebGlContext&, index: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_VALUE);
        return 0;
    }
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok { return read_attrib_field_i32(ctx, ctx.vaos[vidx].attribs[ai], pname); }
    }
    return read_attrib_field_i32(ctx, ctx.default_vao_attribs[ai], pname);
}

fn get_vertex_attrib_fv(ctx: WebGlContext&, index: u32, pname: u32, out: f32[:]) -> bool {
    guard context_ready(ctx) else { return false; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    guard pname == GL_CURRENT_VERTEX_ATTRIB else { record_gl_error(ctx, GL_INVALID_ENUM); return false; }
    guard out.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    let b = (index as i64) * 4;
    out[0] = ctx.current_vertex_attrib_f[b + 0];
    out[1] = ctx.current_vertex_attrib_f[b + 1];
    out[2] = ctx.current_vertex_attrib_f[b + 2];
    out[3] = ctx.current_vertex_attrib_f[b + 3];
    return true;
}

fn get_vertex_attrib_iv(ctx: WebGlContext&, index: u32, pname: u32, out: i32[:]) -> bool {
    guard context_ready(ctx) else { return false; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    guard pname == GL_CURRENT_VERTEX_ATTRIB else { record_gl_error(ctx, GL_INVALID_ENUM); return false; }
    guard out.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    let b = (index as i64) * 4;
    out[0] = ctx.current_vertex_attrib_i[b + 0];
    out[1] = ctx.current_vertex_attrib_i[b + 1];
    out[2] = ctx.current_vertex_attrib_i[b + 2];
    out[3] = ctx.current_vertex_attrib_i[b + 3];
    return true;
}

fn get_vertex_attrib_uiv(ctx: WebGlContext&, index: u32, pname: u32, out: u32[:]) -> bool {
    guard context_ready(ctx) else { return false; }
    guard is_webgl2_context(ctx) else { record_gl_error(ctx, GL_INVALID_OPERATION); return false; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    guard pname == GL_CURRENT_VERTEX_ATTRIB else { record_gl_error(ctx, GL_INVALID_ENUM); return false; }
    guard out.len >= 4 else { record_gl_error(ctx, GL_INVALID_VALUE); return false; }
    let b = (index as i64) * 4;
    out[0] = ctx.current_vertex_attrib_u[b + 0];
    out[1] = ctx.current_vertex_attrib_u[b + 1];
    out[2] = ctx.current_vertex_attrib_u[b + 2];
    out[3] = ctx.current_vertex_attrib_u[b + 3];
    return true;
}

fn get_vertex_attrib_offset(ctx: WebGlContext&, index: u32, pname: u32) -> u64 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_VALUE);
        return 0;
    }
    guard pname == GL_VERTEX_ATTRIB_ARRAY_POINTER else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok { return ctx.vaos[vidx].attribs[ai].offset; }
    }
    return ctx.default_vao_attribs[ai].offset;
}
