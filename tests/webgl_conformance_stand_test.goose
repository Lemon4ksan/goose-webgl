// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Native Goose LIT WebGL 1.0 / 2.0 Conformance Stand modeled directly on
// Khronos WebGL CTS & dEQP edge cases (zero external network/Node deps).
// Runs on BOTH SoftwareNull and live ANGLE GPU (vendor/angle, skipping live
// cases via lit::skip only when vendor/angle is absent).
//
// Categories:
//   1. Khronos gl-initial-state & gl-enum-tests
//   2. Khronos conformance/buffers & conformance2/buffers
//   3. Khronos conformance/glsl, conformance2/glsl3, uniforms & precision
//   4. Khronos conformance/textures & conformance2/textures (NPOT, cubemap, storage, strided unpack)
//   5. Khronos conformance/renderbuffers, conformance2/renderbuffers, FBO & read_pixels
//   6. Khronos conformance2/rendering, primitive restart, sync, query, TFB & multi-context isolation
//
// RUN: goose build -o %t.exe %s
// RUN: %t.exe
import binary;
import std;
import webgl from "..";
import lit from "github.com/Lemon4ksan/goose-lit@v0.1.0";

const ANGLE_LIB_DIR: const u8[:] = "vendor/angle";

fn pack_f32s(vals: const f32[:], out: u8[>..]&) {
    if out.len > 0 { out.clear(); }
    for v in vals {
        binary::write_f32le(out, v);
    }
}

fn pack_u16s(vals: const u16[:], out: u8[>..]&) {
    if out.len > 0 { out.clear(); }
    for v in vals {
        binary::write_u16le(out, v);
    }
}

fn bytes_equal(a: const u8[:], b: const u8[:]) -> bool {
    if a.len != b.len { return false; }
    for i in a.len {
        if a[i] != b[i] { return false; }
    }
    return true;
}

fn f32_near(actual: f32, expected: f32, eps: f32 = 0.01) -> bool {
    let diff = if actual >= expected { actual - expected } else { expected - actual };
    return diff <= eps;
}

fn u8_near(actual: u8, expected: u8) -> bool {
    let diff = if actual >= expected { actual - expected } else { expected - actual };
    return diff <= 2;
}

fn assert_pixel_rgba(
    t:     lit::T&,
    px:    const u8[:],
    width: i32,
    x:     i32,
    y:     i32,
    r:     u8,
    g:     u8,
    b:     u8,
    a:     u8,
    label: const u8[:],
) {
    let off = ((y as i64) * width + x) * 4;
    let ok = u8_near(px[off + 0], r) && u8_near(px[off + 1], g) && u8_near(px[off + 2], b) &&
        u8_near(px[off + 3], a);
    if !ok {
        print(
            "PIXEL MISMATCH ",
            label,
            " at (",
            x,
            ",",
            y,
            "): got=(",
            px[off + 0],
            ",",
            px[off + 1],
            ",",
            px[off + 2],
            ",",
            px[off + 3],
            ") want=(",
            r,
            ",",
            g,
            ",",
            b,
            ",",
            a,
            ")",
        );
    }
    t.assert_true(ok, label);
}

fn open_sw_ctx(t: lit::T&, ctx: webgl::WebGlContext&, w: u32, h: u32) -> bool {
    let err = webgl::webgl_create_context(ctx, w, h, webgl::WebGlBackend.SoftwareNull);
    t.assert_true(err == webgl::WebGlError.Ok, "SoftwareNull context created");
    return err == webgl::WebGlError.Ok;
}

fn open_live_ctx(t: lit::T&, ctx: webgl::WebGlContext&, w: u32, h: u32) -> bool {
    if !webgl::webgl_probe_angle(ANGLE_LIB_DIR) {
        lit::skip(t, "vendor/angle DLLs absent");
        return false;
    }
    let attrs = webgl::WebGlContextAttributes { antialias: false, .. };
    let err = webgl::webgl_create_context(
        ctx,
        w,
        h,
        webgl::WebGlBackend.AutoAngle,
        webgl::WebGlLimits { .. },
        ANGLE_LIB_DIR,
        attrs,
        webgl::WebGlAnglePlatform.Auto,
    );
    t.assert_true(err == webgl::WebGlError.Ok, "live ANGLE context created");
    t.assert_true(
        ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3,
        "live ANGLE GLES3 active",
    );
    return err == webgl::WebGlError.Ok && ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3;
}

fn build_program(
    t:      lit::T&,
    ctx:    webgl::WebGlContext&,
    vs_src: const u8[:],
    fs_src: const u8[:],
    label:  const u8[:],
) -> u32 {
    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, vs_src);
    webgl::shader_source(ctx, fs, fs_src);
    t.assert_true(webgl::compile_shader(ctx, vs), label);
    t.assert_true(webgl::compile_shader(ctx, fs), label);
    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    t.assert_true(webgl::link_program(ctx, prog), label);
    webgl::detach_shader(ctx, prog, vs);
    webgl::detach_shader(ctx, prog, fs);
    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    return prog;
}

fn bind_fullscreen_quad(ctx: webgl::WebGlContext&, loc: u32) -> u32 {
    var verts: f32[12] = [
        -1.0, -1.0, 1.0, -1.0, 1.0, 1.0,
        -1.0, -1.0, 1.0, 1.0, -1.0, 1.0,
    ];
    var vbytes: u8[>..] = [];
    pack_f32s(verts[..], vbytes);
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, loc);
    webgl::vertex_attrib_pointer(ctx, loc, 2, webgl::GL_FLOAT, false, 8, 0);
    return vbo;
}

// ============================================================================
// 1. Khronos gl-initial-state & gl-enum-tests
// ============================================================================

fn verify_initial_state_caps_and_masks(sub: lit::T&, ctx: webgl::WebGlContext&, w: i32, h: i32) {
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "initial get_error == NO_ERROR");

    var vp: i32[4] = [-1; 4];
    sub.assert_eq(webgl::get_parameter_iv(ctx, webgl::GL_VIEWPORT, vp[..]), 4, "VIEWPORT len");
    sub.assert_true(vp[0] == 0 && vp[1] == 0 && vp[2] == w && vp[3] == h, "VIEWPORT == [0,0,w,h]");

    var sc: i32[4] = [-1; 4];
    sub.assert_eq(webgl::get_parameter_iv(ctx, webgl::GL_SCISSOR_BOX, sc[..]), 4, "SCISSOR_BOX len");
    sub.assert_true(sc[0] == 0 && sc[1] == 0 && sc[2] == w && sc[3] == h, "SCISSOR_BOX == [0,0,w,h]");

    var cc: f32[4] = [-1.0; 4];
    sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_COLOR_CLEAR_VALUE, cc[..]), 4, "COLOR_CLEAR_VALUE len");
    sub.assert_true(
        f32_near(cc[0], 0.0) && f32_near(cc[1], 0.0) && f32_near(cc[2], 0.0) && f32_near(cc[3], 0.0),
        "COLOR_CLEAR_VALUE == [0,0,0,0]",
    );
    sub.assert_true(
        f32_near(webgl::get_parameter_f32(ctx, webgl::GL_DEPTH_CLEAR_VALUE), 1.0),
        "DEPTH_CLEAR_VALUE == 1.0",
    );
    sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_CLEAR_VALUE), 0, "STENCIL_CLEAR_VALUE == 0");

    var cm: i32[4] = [0; 4];
    sub.assert_eq(webgl::get_parameter_iv(ctx, webgl::GL_COLOR_WRITEMASK, cm[..]), 4, "COLOR_WRITEMASK len");
    sub.assert_true(cm[0] == 1 && cm[1] == 1 && cm[2] == 1 && cm[3] == 1, "COLOR_WRITEMASK == [1,1,1,1]");
    sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_DEPTH_WRITEMASK), "DEPTH_WRITEMASK == true");

    sub.assert_true(webgl::is_enabled(ctx, webgl::GL_DITHER), "DITHER == true");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_BLEND), "BLEND == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_DEPTH_TEST), "DEPTH_TEST == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_STENCIL_TEST), "STENCIL_TEST == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_CULL_FACE), "CULL_FACE == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_SCISSOR_TEST), "SCISSOR_TEST == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_POLYGON_OFFSET_FILL), "POLYGON_OFFSET_FILL == false");
    sub.assert_false(webgl::is_enabled(ctx, webgl::GL_RASTERIZER_DISCARD), "RASTERIZER_DISCARD == false");
    sub.assert_false(
        webgl::is_enabled(ctx, webgl::GL_PRIMITIVE_RESTART_FIXED_INDEX),
        "PRIMITIVE_RESTART_FIXED_INDEX == false",
    );
}

fn verify_initial_state_modes_and_enums(sub: lit::T&, ctx: webgl::WebGlContext&) {
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_DEPTH_FUNC),
        webgl::GL_LESS as! i32,
        "DEPTH_FUNC == LESS",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_CULL_FACE_MODE),
        webgl::GL_BACK as! i32,
        "CULL_FACE_MODE == BACK",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_FRONT_FACE),
        webgl::GL_CCW as! i32,
        "FRONT_FACE == CCW",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_EQUATION_RGB),
        webgl::GL_FUNC_ADD as! i32,
        "BLEND_EQUATION_RGB == FUNC_ADD",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_EQUATION_ALPHA),
        webgl::GL_FUNC_ADD as! i32,
        "BLEND_EQUATION_ALPHA == FUNC_ADD",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_SRC_RGB),
        webgl::GL_ONE as! i32,
        "BLEND_SRC_RGB == ONE",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_DST_RGB),
        webgl::GL_ZERO as! i32,
        "BLEND_DST_RGB == ZERO",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_SRC_ALPHA),
        webgl::GL_ONE as! i32,
        "BLEND_SRC_ALPHA == ONE",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_BLEND_DST_ALPHA),
        webgl::GL_ZERO as! i32,
        "BLEND_DST_ALPHA == ZERO",
    );
    sub.assert_eq(
        webgl::get_parameter_i32(ctx, webgl::GL_ACTIVE_TEXTURE),
        webgl::GL_TEXTURE0 as! i32,
        "ACTIVE_TEXTURE == TEXTURE0",
    );
    sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_PACK_ALIGNMENT), 4, "PACK_ALIGNMENT == 4");
    sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_UNPACK_ALIGNMENT), 4, "UNPACK_ALIGNMENT == 4");
    sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL), "UNPACK_FLIP_Y == false");
    sub.assert_false(
        webgl::get_parameter_bool(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL),
        "UNPACK_PREMULTIPLY_ALPHA == false",
    );
    var dr: f32[2] = [-1.0; 2];
    sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_DEPTH_RANGE, dr[..]), 2, "DEPTH_RANGE len");
    sub.assert_true(f32_near(dr[0], 0.0) && f32_near(dr[1], 1.0), "DEPTH_RANGE == [0,1]");
    sub.assert_true(f32_near(webgl::get_parameter_f32(ctx, webgl::GL_LINE_WIDTH), 1.0), "LINE_WIDTH == 1.0");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "clean after initial state queries");
}

fn verify_invalid_enum_rejections(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let bad: u32 = 0xDEAD;
    webgl::enable(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "enable(bad) INVALID_ENUM");
    webgl::disable(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "disable(bad) INVALID_ENUM");
    webgl::depth_func(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "depth_func(bad) INVALID_ENUM");
    webgl::cull_face(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "cull_face(bad) INVALID_ENUM");
    webgl::front_face(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "front_face(bad) INVALID_ENUM");
    webgl::blend_func(ctx, bad, webgl::GL_ZERO);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "blend_func(bad) INVALID_ENUM");
    webgl::blend_func_separate(ctx, webgl::GL_ONE, bad, webgl::GL_ONE, webgl::GL_ZERO);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "blend_func_separate(bad) INVALID_ENUM");
    webgl::blend_equation(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "blend_equation(bad) INVALID_ENUM");
    webgl::blend_equation_separate(ctx, webgl::GL_FUNC_ADD, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "blend_equation_separate(bad) INVALID_ENUM");
    webgl::stencil_func(ctx, bad, 0, 0xFF);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "stencil_func(bad) INVALID_ENUM");
    webgl::stencil_op(ctx, bad, webgl::GL_KEEP, webgl::GL_KEEP);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "stencil_op(bad) INVALID_ENUM");
    webgl::hint(ctx, bad, webgl::GL_DONT_CARE);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "hint(bad target) INVALID_ENUM");
    webgl::pixel_storei(ctx, bad, 1);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "pixel_storei(bad) INVALID_ENUM");
    webgl::active_texture(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "active_texture(bad) INVALID_ENUM");
    webgl::bind_buffer(ctx, bad, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bind_buffer(bad) INVALID_ENUM");
    webgl::bind_texture(ctx, bad, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bind_texture(bad) INVALID_ENUM");
    let tmp_tex = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tmp_tex);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, bad, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "tex_parameteri(bad pname) INVALID_ENUM");
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, 0);
    webgl::delete_texture(ctx, tmp_tex);
    sub.assert_eq(webgl::create_shader(ctx, bad), webgl::WEBGL_HANDLE_NONE, "create_shader(bad) == 0");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "create_shader(bad) INVALID_ENUM");
    let _ = webgl::get_parameter_i32(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "get_parameter_i32(bad) INVALID_ENUM");
    let _ = webgl::get_parameter_f32(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "get_parameter_f32(bad) INVALID_ENUM");
    let _ = webgl::get_parameter_bool(ctx, bad);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "get_parameter_bool(bad) INVALID_ENUM");
    var s: u8[>..] = [];
    sub.assert_false(webgl::get_parameter_str(ctx, bad, s), "get_parameter_str(bad) false");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "get_parameter_str(bad) INVALID_ENUM");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "error queue drained");
}

fn test_sw_initial_state_and_enums(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_sw_ctx(sub, ctx, 40, 24) else { return; }
    verify_initial_state_caps_and_masks(sub, ctx, 40, 24);
    verify_initial_state_modes_and_enums(sub, ctx);
    verify_invalid_enum_rejections(sub, ctx);
    webgl::webgl_destroy_context(ctx);
}

fn test_live_initial_state_and_enums(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 48, 32) else { return; }
    verify_initial_state_caps_and_masks(sub, ctx, 48, 32);
    verify_initial_state_modes_and_enums(sub, ctx);
    verify_invalid_enum_rejections(sub, ctx);
    webgl::webgl_destroy_context(ctx);
}

// ============================================================================
// 2. Khronos conformance/buffers & conformance2/buffers
// ============================================================================

fn verify_buffer_target_separation(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "bind ebo to ELEMENT_ARRAY_BUFFER");

    let non_copy_other_targets: u32[5] = [
        webgl::GL_ARRAY_BUFFER,
        webgl::GL_UNIFORM_BUFFER,
        webgl::GL_PIXEL_PACK_BUFFER,
        webgl::GL_PIXEL_UNPACK_BUFFER,
        webgl::GL_TRANSFORM_FEEDBACK_BUFFER,
    ];
    for tgt in non_copy_other_targets {
        webgl::bind_buffer(ctx, tgt, ebo);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "ELEMENT_ARRAY_BUFFER rejected on non-copy non-element target",
        );
    }
    // WebGL 2.0 allows binding an element buffer to COPY_READ_BUFFER / COPY_WRITE_BUFFER.
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, ebo);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_NO_ERROR,
        "ELEMENT_ARRAY_BUFFER allowed on COPY_READ_BUFFER",
    );
    webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, ebo);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_NO_ERROR,
        "ELEMENT_ARRAY_BUFFER allowed on COPY_WRITE_BUFFER",
    );

    let other_targets: u32[7] = [
        webgl::GL_ARRAY_BUFFER,
        webgl::GL_UNIFORM_BUFFER,
        webgl::GL_COPY_READ_BUFFER,
        webgl::GL_COPY_WRITE_BUFFER,
        webgl::GL_PIXEL_PACK_BUFFER,
        webgl::GL_PIXEL_UNPACK_BUFFER,
        webgl::GL_TRANSFORM_FEEDBACK_BUFFER,
    ];

    let gen_buf = webgl::create_buffer(ctx);
    for tgt in other_targets {
        webgl::bind_buffer(ctx, tgt, gen_buf);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "generic buffer rebinds across non-element targets");
    }
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, gen_buf);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "non-element buffer rejected on ELEMENT_ARRAY_BUFFER",
    );
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 0);
    for tgt in other_targets {
        webgl::bind_buffer(ctx, tgt, 0);
    }
    webgl::delete_buffer(ctx, ebo);
    webgl::delete_buffer(ctx, gen_buf);
}

fn verify_buffer_sub_data_and_copy(sub: lit::T&, ctx: webgl::WebGlContext&, verify_gpu_readback: bool) {
    let b = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, b);
    let init_bytes: u8[16] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    webgl::buffer_data(ctx, webgl::GL_COPY_READ_BUFFER, init_bytes[..], webgl::GL_DYNAMIC_DRAW);
    sub.assert_eq(
        webgl::get_buffer_parameter(ctx, webgl::GL_COPY_READ_BUFFER, webgl::GL_BUFFER_SIZE),
        16,
        "buffer size == 16",
    );

    // Boundary offset 0, exact end (empty at 16, 1 byte at 15), 1 past end (16 + 1, 15 + 2, offset 17).
    let head:  u8[2] = [99, 98];
    let tail:  u8[1] = [77];
    let empty: u8[0] = [];
    let two:   u8[2] = [1, 2];
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, head[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "buffer_sub_data offset 0 ok");
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 15, tail[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "buffer_sub_data last byte ok");
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 16, empty[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "buffer_sub_data 0 bytes at exact end ok");
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 16, tail[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "buffer_sub_data 1 byte past end rejected");
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 15, two[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "buffer_sub_data straddling end rejected");
    webgl::buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 17, empty[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "buffer_sub_data offset > size rejected");

    // Self-copy overlap vs non-overlap.
    webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, b);
    webgl::copy_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, webgl::GL_COPY_WRITE_BUFFER, 0, 4, 8);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "self-copy overlapping rejected");
    webgl::copy_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, webgl::GL_COPY_WRITE_BUFFER, 0, 8, 8);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "self-copy non-overlapping ok");

    // Cross-type copy (ELEMENT_ARRAY_BUFFER -> COPY_WRITE_BUFFER) rejected.
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    webgl::buffer_data_alloc(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 16, webgl::GL_STATIC_DRAW);
    webgl::copy_buffer_sub_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, webgl::GL_COPY_WRITE_BUFFER, 0, 0, 4);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "copy ELEMENT_ARRAY_BUFFER -> generic buffer rejected",
    );

    if verify_gpu_readback {
        var got: u8[16] = [0; 16];
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, got[..]),
            "GPU get_buffer_sub_data ok",
        );
        sub.assert_eq(got[0], 99, "head[0] == 99");
        sub.assert_eq(got[1], 98, "head[1] == 98");
        sub.assert_eq(got[8], 99, "self-copied [8] == 99");
        sub.assert_eq(got[9], 98, "self-copied [9] == 98");
        sub.assert_eq(got[10], 3, "self-copied [10] == 3");
        sub.assert_eq(got[15], 8, "self-copied [15] == 8");
    }
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 0);
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, 0);
    webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, 0);
    webgl::delete_buffer(ctx, ebo);
    webgl::delete_buffer(ctx, b);
}

fn verify_bind_buffer_range_rules(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let align_i32 = webgl::get_parameter_i32(ctx, webgl::GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT);
    sub.assert_true(align_i32 > 0 && (align_i32 & (align_i32 - 1)) == 0, "UBO alignment is positive power of 2");
    let align = align_i32 as u64;

    let ubo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_UNIFORM_BUFFER, ubo);
    webgl::buffer_data_alloc(ctx, webgl::GL_UNIFORM_BUFFER, align * 2 + 64, webgl::GL_STATIC_DRAW);

    // Valid aligned range.
    webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 0, ubo, align, 32);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "aligned UBO range accepted");
    sub.assert_eq(
        webgl::get_indexed_parameter_u32(ctx, webgl::GL_UNIFORM_BUFFER_BINDING, 0),
        ubo,
        "indexed UBO binding matches",
    );
    sub.assert_eq(
        webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_START, 0),
        align as! i64,
        "indexed UBO start matches",
    );
    sub.assert_eq(
        webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_SIZE, 0),
        32,
        "indexed UBO size matches",
    );

    // Zero size rejected.
    webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 0, ubo, 0, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "bind_buffer_range size==0 rejected");

    // Misaligned offset rejected (when align > 1).
    if align > 1 {
        webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 0, ubo, align + 4, 16);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "misaligned UBO offset rejected");
    }

    // Out-of-bounds index rejected.
    webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 999, ubo, 0, 16);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "OOB binding index rejected");

    // TFB range requires 4-byte offset & size alignment.
    let tfb = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, tfb);
    webgl::buffer_data_alloc(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 64, webgl::GL_DYNAMIC_READ);
    webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, tfb, 2, 16);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "TFB unaligned offset rejected");
    webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, tfb, 4, 14);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "TFB unaligned size rejected");
    webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, tfb, 4, 16);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "TFB 4-byte aligned range accepted");

    webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 0, 0);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, 0);
    webgl::delete_buffer(ctx, ubo);
    webgl::delete_buffer(ctx, tfb);
}

fn test_sw_buffers_conformance(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_sw_ctx(sub, ctx, 16, 16) else { return; }
    verify_buffer_target_separation(sub, ctx);
    verify_buffer_sub_data_and_copy(sub, ctx, false);
    verify_bind_buffer_range_rules(sub, ctx);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "sw buffers clean");
    webgl::webgl_destroy_context(ctx);
}

fn test_live_buffers_conformance(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 16, 16) else { return; }
    verify_buffer_target_separation(sub, ctx);
    verify_buffer_sub_data_and_copy(sub, ctx, true);
    verify_bind_buffer_range_rules(sub, ctx);

    // Live GPU bind_buffer_range offset verification: render from offset == align in a 2-slot UBO.
    let align = webgl::get_parameter_i32(ctx, webgl::GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT) as u64;
    let total = (align + 16) as i64;
    var ubo_mem: u8[>..] = [];
    for _ in 0..total { ubo_mem.push(0); }
    var slot0: u8[>..] = [];
    var slot1: u8[>..] = [];
    pack_f32s([1.0, 0.0, 0.0, 1.0], slot0);
    pack_f32s([0.0, 1.0, 0.5, 1.0], slot1);
    for i in 16 {
        ubo_mem[i] = slot0[i];
        ubo_mem[(align as i64) + i] = slot1[i];
    }

    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nlayout(std140) uniform UColor { vec4 uCol; };\nout vec4 oColor;\nvoid main() { oColor = uCol; }\n";
    let prog = build_program(sub, ctx, vs, fs, "ubo range prog");
    webgl::use_program(ctx, prog);
    let blk = webgl::get_uniform_block_index(ctx, prog, "UColor");
    webgl::uniform_block_binding(ctx, prog, blk, 0);

    let ubo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_UNIFORM_BUFFER, ubo);
    webgl::buffer_data(ctx, webgl::GL_UNIFORM_BUFFER, ubo_mem[..], webgl::GL_STATIC_DRAW);
    webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 0, ubo, align, 16);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = bind_fullscreen_quad(ctx, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    var px: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback UBO range");
    assert_pixel_rgba(sub, px[..], 16, 8, 8, 0, 255, 128, 255, "GPU read UBO slot at aligned offset");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live buffers clean");
    webgl::webgl_destroy_context(ctx);
}

// ============================================================================
// 3. Khronos conformance/glsl & conformance2/glsl3 + uniforms + precision
// ============================================================================

fn test_sw_glsl_and_uniforms(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_sw_ctx(sub, ctx, 16, 16) else { return; }

    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, "#version 300 es\nin vec2 aPos; void main() { gl_Position = vec4(aPos,0,1); }");
    webgl::shader_source(ctx, fs, "#version 300 es\nprecision highp float; out vec4 o; void main() { o = vec4(1); }");
    sub.assert_true(webgl::compile_shader(ctx, vs), "sw vs compile");
    sub.assert_true(webgl::compile_shader(ctx, fs), "sw fs compile");

    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);

    // bind_attrib_location gl_ prefix & bounds validation.
    webgl::bind_attrib_location(ctx, prog, 0, "gl_VertexID");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "gl_ prefix rejected");
    webgl::bind_attrib_location(ctx, prog, 0, "");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "empty attrib name rejected");
    webgl::bind_attrib_location(ctx, prog, 999, "aPos");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "OOB attrib index rejected");
    webgl::bind_attrib_location(ctx, prog, 2, "aPos");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "valid bind_attrib_location ok");

    sub.assert_true(webgl::link_program(ctx, prog), "sw link ok");

    // Detached-shader & deferred-deletion semantics.
    var attached: u32[4] = [0; 4];
    sub.assert_eq(webgl::get_attached_shaders(ctx, prog, attached[..]), 2, "2 attached shaders");
    webgl::delete_shader(ctx, vs);
    sub.assert_eq(
        webgl::get_shader_parameter(ctx, vs, webgl::GL_DELETE_STATUS),
        1,
        "attached deleted shader has DELETE_STATUS == 1",
    );
    sub.assert_false(webgl::is_shader(ctx, vs), "marked-for-deletion shader is_shader == false");
    webgl::detach_shader(ctx, prog, vs);
    webgl::detach_shader(ctx, prog, fs);
    sub.assert_eq(webgl::get_attached_shaders(ctx, prog, attached[..]), 0, "0 attached after detach");
    let _ = webgl::get_shader_parameter(ctx, vs, webgl::GL_DELETE_STATUS);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_VALUE,
        "deferred-deleted shader finalized upon detach",
    );
    webgl::detach_shader(ctx, prog, fs);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double detach rejected");
    webgl::delete_shader(ctx, fs);
    sub.assert_false(webgl::is_shader(ctx, fs), "detached+deleted fs is_shader == false");

    // Uniform vector/uint/matrix slice validation.
    webgl::use_program(ctx, prog);
    let bad3:   f32[3]  = [1.0, 2.0, 3.0];
    let bad5:   f32[5]  = [1.0, 2.0, 3.0, 4.0, 5.0];
    let bad_u3: u32[3]  = [1, 2, 3];
    let m2x3:   f32[6]  = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0];
    let m3x4:   f32[12] = [1.0; 12];
    webgl::uniform4fv(ctx, 0, bad3[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "uniform4fv len=3 rejected");
    webgl::uniform2uiv(ctx, 0, bad_u3[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "uniform2uiv len=3 rejected");
    webgl::uniform_matrix2fv(ctx, 0, false, bad3[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "uniform_matrix2fv len=3 rejected");
    webgl::uniform_matrix2x3fv(ctx, 0, true, bad5[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "uniform_matrix2x3fv len=5 rejected");
    webgl::uniform_matrix2x3fv(ctx, 0, true, m2x3[..]);
    webgl::uniform_matrix3x4fv(ctx, 0, false, m3x4[..]);
    webgl::uniform4ui(ctx, 0, 10, 20, 30, 40);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "valid matrix/uint uniform calls ok");

    // get_shader_precision_format invalid enum rejection.
    var rmin: i32 = 0;
    var rmax: i32 = 0;
    var prec: i32 = 0;
    sub.assert_false(
        webgl::get_shader_precision_format(ctx, 0xDEAD, webgl::GL_HIGH_FLOAT, rmin, rmax, prec),
        "precision format bad shader type false",
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "precision format bad shader INVALID_ENUM");
    sub.assert_false(
        webgl::get_shader_precision_format(ctx, webgl::GL_VERTEX_SHADER, 0xDEAD, rmin, rmax, prec),
        "precision format bad prec type false",
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "precision format bad prec INVALID_ENUM");
    webgl::webgl_destroy_context(ctx);
}

fn verify_live_glsl_errors_and_aliasing(sub: lit::T&, ctx: webgl::WebGlContext&) {
    // Compile error path.
    let bad_sh = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, bad_sh, "#version 300 es\nvoid main() { undefined_var = 42; }\n");
    sub.assert_false(webgl::compile_shader(ctx, bad_sh), "bad GLSL fails compile");
    sub.assert_eq(
        webgl::get_shader_parameter(ctx, bad_sh, webgl::GL_COMPILE_STATUS),
        0,
        "COMPILE_STATUS == 0",
    );
    var slog: u8[>..] = [];
    sub.assert_true(webgl::get_shader_info_log(ctx, bad_sh, slog), "bad shader info log ok");
    sub.assert_true(slog.len > 0, "bad shader info log non-empty");
    webgl::delete_shader(ctx, bad_sh);

    // Link error path: VS outputs vec4 v_a, FS expects mismatched varying name / missing FS.
    let vs_only = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    webgl::shader_source(ctx, vs_only, "#version 300 es\nin vec2 aPos; void main() { gl_Position = vec4(aPos,0,1); }\n");
    sub.assert_true(webgl::compile_shader(ctx, vs_only), "vs_only compiles");
    let bad_prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, bad_prog, vs_only);
    sub.assert_false(webgl::link_program(ctx, bad_prog), "program without FS fails link");
    sub.assert_eq(webgl::get_program_parameter(ctx, bad_prog, webgl::GL_LINK_STATUS), 0, "LINK_STATUS == 0");
    var plog: u8[>..] = [];
    sub.assert_true(webgl::get_program_info_log(ctx, bad_prog, plog), "bad link log ok");
    sub.assert_true(plog.len > 0, "bad link log non-empty");
    webgl::detach_shader(ctx, bad_prog, vs_only);
    webgl::delete_shader(ctx, vs_only);
    webgl::delete_program(ctx, bad_prog);

    // bind_attrib_location: gl_ rejected, explicit binding honored, aliasing fails link.
    let vs_al = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs_al = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(
        ctx,
        vs_al,
        "#version 300 es\nin vec2 aPos;\nin vec4 aCol;\nout vec4 vCol;\nvoid main() { vCol = aCol; gl_Position = vec4(aPos,0.0,1.0); }\n",
    );
    webgl::shader_source(
        ctx,
        fs_al,
        "#version 300 es\nprecision highp float;\nin vec4 vCol;\nout vec4 oColor;\nvoid main() { oColor = vCol; }\n",
    );
    sub.assert_true(webgl::compile_shader(ctx, vs_al), "alias vs compiles");
    sub.assert_true(webgl::compile_shader(ctx, fs_al), "alias fs compiles");
    let alias_prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, alias_prog, vs_al);
    webgl::attach_shader(ctx, alias_prog, fs_al);
    webgl::bind_attrib_location(ctx, alias_prog, 0, "gl_Position");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "live gl_ prefix rejected");

    // Alias both active attributes to location 1 -> link must fail per WebGL/ES spec.
    webgl::bind_attrib_location(ctx, alias_prog, 1, "aPos");
    webgl::bind_attrib_location(ctx, alias_prog, 1, "aCol");
    sub.assert_false(webgl::link_program(ctx, alias_prog), "aliased active attribs fail link");

    // Assign distinct locations 3 and 5 -> link succeeds and locations match!
    webgl::bind_attrib_location(ctx, alias_prog, 3, "aPos");
    webgl::bind_attrib_location(ctx, alias_prog, 5, "aCol");
    sub.assert_true(webgl::link_program(ctx, alias_prog), "distinct bound attribs link ok");
    sub.assert_eq(webgl::get_attrib_location(ctx, alias_prog, "aPos"), 3, "aPos bound at 3");
    sub.assert_eq(webgl::get_attrib_location(ctx, alias_prog, "aCol"), 5, "aCol bound at 5");
    webgl::detach_shader(ctx, alias_prog, vs_al);
    webgl::detach_shader(ctx, alias_prog, fs_al);
    webgl::delete_shader(ctx, vs_al);
    webgl::delete_shader(ctx, fs_al);
    webgl::delete_program(ctx, alias_prog);
}

fn verify_live_precision_formats(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let sh_types: u32[2] = [webgl::GL_VERTEX_SHADER, webgl::GL_FRAGMENT_SHADER];
    let p_types: u32[6] = [
        webgl::GL_LOW_FLOAT,
        webgl::GL_MEDIUM_FLOAT,
        webgl::GL_HIGH_FLOAT,
        webgl::GL_LOW_INT,
        webgl::GL_MEDIUM_INT,
        webgl::GL_HIGH_INT,
    ];
    for st in sh_types {
        for pt in p_types {
            var rmin: i32 = -1;
            var rmax: i32 = -1;
            var prec: i32 = -1;
            sub.assert_true(
                webgl::get_shader_precision_format(ctx, st, pt, rmin, rmax, prec),
                "get_shader_precision_format ok",
            );
            sub.assert_true(rmin > 0 && rmax > 0, "precision range > 0");
            if pt == webgl::GL_HIGH_FLOAT {
                sub.assert_true(rmin >= 127 && rmax >= 127 && prec >= 23, "HIGH_FLOAT >= IEEE754 fp32");
            }
        }
    }
}

fn test_live_glsl_and_uniforms(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 16, 16) else { return; }

    verify_live_glsl_errors_and_aliasing(sub, ctx);
    verify_live_precision_formats(sub, ctx);

    // Uniform GPU roundtrip (float vec, int vec, uint vec, square & non-square transposed matrix)
    // + detached-shader deletion live render verification.
    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nuniform vec3 uVec;\nuniform ivec2 uIVec;\nuniform uvec4 uUVec;\nuniform mat2x3 uMat23;\nout vec4 oColor;\nvoid main() {\n  vec3 c = uVec * 0.25 + vec3(uIVec.x, uIVec.y, 0.0) * 0.01 + vec3(uUVec.xyz) * 0.001 + uMat23[0] * 0.1 + uMat23[1] * 0.1;\n  oColor = vec4(clamp(c, 0.0, 1.0), 1.0);\n}\n";
    let prog = build_program(sub, ctx, vs, fs, "uniform roundtrip prog");
    webgl::use_program(ctx, prog);

    let l_vec = webgl::get_uniform_location(ctx, prog, "uVec");
    let l_ivec = webgl::get_uniform_location(ctx, prog, "uIVec");
    let l_uvec = webgl::get_uniform_location(ctx, prog, "uUVec");
    let l_m23 = webgl::get_uniform_location(ctx, prog, "uMat23");
    sub.assert_true(l_vec >= 0 && l_ivec >= 0 && l_uvec >= 0 && l_m23 >= 0, "all uniform locs resolved");

    let v3: f32[3] = [0.4, 0.8, 0.2];
    let i2: i32[2] = [10, -5];
    let u4: u32[4] = [1, 2, 3, 400];
    // Row-major 3x2 input transposed into column-major mat2x3 (2 cols x 3 rows):
    // row0=[1,4], row1=[2,5], row2=[3,6] -> col0=[1,2,3], col1=[4,5,6]
    let m23_row: f32[6] = [1.0, 4.0, 2.0, 5.0, 3.0, 6.0];
    webgl::uniform3fv(ctx, l_vec, v3[..]);
    webgl::uniform2iv(ctx, l_ivec, i2[..]);
    webgl::uniform4uiv(ctx, l_uvec, u4[..]);
    webgl::uniform_matrix2x3fv(ctx, l_m23, true, m23_row[..]);

    var out_f: f32[6] = [0.0; 6];
    var out_i: i32[2] = [0; 2];
    var out_u: u32[4] = [0; 4];
    sub.assert_true(webgl::get_uniform_fv(ctx, prog, l_vec, out_f[0..3]), "get_uniform_fv vec3 ok");
    sub.assert_true(
        f32_near(out_f[0], 0.4) && f32_near(out_f[1], 0.8) && f32_near(out_f[2], 0.2),
        "vec3 roundtrip exact",
    );
    sub.assert_true(webgl::get_uniform_iv(ctx, prog, l_ivec, out_i[..]), "get_uniform_iv ivec2 ok");
    sub.assert_true(out_i[0] == 10 && out_i[1] == -5, "ivec2 roundtrip exact");
    sub.assert_true(webgl::get_uniform_uiv(ctx, prog, l_uvec, out_u[..]), "get_uniform_uiv uvec4 ok");
    sub.assert_true(out_u[0] == 1 && out_u[1] == 2 && out_u[2] == 3 && out_u[3] == 400, "uvec4 roundtrip exact");
    sub.assert_true(webgl::get_uniform_fv(ctx, prog, l_m23, out_f[..]), "get_uniform_fv mat2x3 ok");
    sub.assert_true(
        f32_near(out_f[0], 1.0) && f32_near(out_f[1], 2.0) && f32_near(out_f[2], 3.0) &&
            f32_near(out_f[3], 4.0) && f32_near(out_f[4], 5.0) && f32_near(out_f[5], 6.0),
        "transposed mat2x3 column-major roundtrip exact",
    );

    // Active attrib & uniform introspection sanity.
    sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ACTIVE_ATTRIBUTES), 1, "1 active attrib");
    sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ACTIVE_UNIFORMS), 4, "4 active uniforms");
    var sz: i32     = 0;
    var ty: u32     = 0;
    var nm: u8[>..] = [];
    sub.assert_true(webgl::get_active_attrib(ctx, prog, 0, sz, ty, nm), "get_active_attrib(0) ok");
    sub.assert_true(sz == 1 && ty == webgl::GL_FLOAT_VEC2 && bytes_equal(nm[..], "aPos"), "active attrib metadata");
    sub.assert_true(webgl::get_active_uniform(ctx, prog, 0, sz, ty, nm), "get_active_uniform(0) ok");
    sub.assert_true(sz == 1 && nm.len > 0, "active uniform 0 valid");

    // Draw using program whose shaders were already detached and deleted in build_program.
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = bind_fullscreen_quad(ctx, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    var px: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback detached-shader render");
    // Expected RGB: R = 0.1 + 0.1 + 0.001 + 0.5 = 0.701 (179), G = 0.2 - 0.05 + 0.002 + 0.7 = 0.852 (217),
    // B = 0.05 + 0.003 + 0.9 = 0.953 (243).
    assert_pixel_rgba(sub, px[..], 16, 8, 8, 179, 217, 243, 255, "uniforms + detached-shader render pixel matches");

    // Deferred program deletion while currently bound: DELETE_STATUS == 1, draw still works, finalized on unbind.
    webgl::delete_program(ctx, prog);
    sub.assert_eq(
        webgl::get_program_parameter(ctx, prog, webgl::GL_DELETE_STATUS),
        1,
        "bound deleted program has DELETE_STATUS == 1",
    );
    sub.assert_false(webgl::is_program(ctx, prog), "marked-for-deletion program is_program == false");
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback delete_pending bound program");
    assert_pixel_rgba(sub, px[..], 16, 8, 8, 179, 217, 243, 255, "bound delete_pending program still draws");
    webgl::use_program(ctx, 0);
    let _ = webgl::get_program_parameter(ctx, prog, webgl::GL_DELETE_STATUS);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_VALUE,
        "deferred-deleted program finalized upon use_program(0)",
    );

    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live glsl/uniforms clean");
    webgl::webgl_destroy_context(ctx);
}

// ============================================================================
// 4. Khronos conformance/textures & conformance2/textures
// ============================================================================

fn test_sw_textures_conformance(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_sw_ctx(sub, ctx, 16, 16) else { return; }

    // tex_storage_2d immutability & validation.
    let t2 = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, t2);
    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 5, webgl::GL_RGBA8, 4, 4);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "excessive mip levels rejected");

    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 3, webgl::GL_RGBA8, 4, 4);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_storage_2d 4x4x3 ok");
    sub.assert_eq(
        webgl::get_tex_parameter_i32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_IMMUTABLE_FORMAT),
        1,
        "2D TEXTURE_IMMUTABLE_FORMAT == 1",
    );
    sub.assert_eq(
        webgl::get_tex_parameter_i32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_IMMUTABLE_LEVELS),
        3,
        "2D TEXTURE_IMMUTABLE_LEVELS == 3",
    );
    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 1, webgl::GL_RGBA8, 4, 4);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "2D immutable re-storage rejected");
    let px4: u8[64] = [255; 64];
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA,
        4,
        4,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        px4[..],
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "tex_image_2d on immutable rejected");
    webgl::tex_sub_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, 3, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px4[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "tex_sub_image_2d OOB rejected");

    // Strided 2D unpack buffer size validation.
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, 4);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_PIXELS, 1);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_ROWS, 1);
    let short_buf: u8[16] = [0; 16];
    webgl::tex_sub_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        0,
        0,
        2,
        2,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        short_buf[..],
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "short strided 2D unpack rejected");
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_PIXELS, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_ROWS, 0);

    // tex_storage_3d immutability & cubemap non-square rejection.
    let t3 = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, t3);
    webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 2, webgl::GL_RGBA8, 4, 4, 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_storage_3d 4x4x2 ok");
    webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 1, webgl::GL_RGBA8, 4, 4, 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "3D immutable re-storage rejected");

    let tcube = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_CUBE_MAP, tcube);
    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_CUBE_MAP, 1, webgl::GL_RGBA8, 4, 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "non-square cubemap storage rejected");

    // NPOT 3x5 upload & border != 0 rejection.
    let tnpot = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tnpot);
    let npot_px: u8[3 * 5 * 4] = [128; 3 * 5 * 4];
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA,
        3,
        5,
        1,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        npot_px[..],
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "border != 0 rejected");
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA,
        3,
        5,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        npot_px[..],
    );
    webgl::generate_mipmap(ctx, webgl::GL_TEXTURE_2D);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "sw NPOT upload & mipmap ok");
    webgl::webgl_destroy_context(ctx);
}

fn verify_live_npot_and_cubemap(sub: lit::T&, ctx: webgl::WebGlContext&) {
    // 1. NPOT 3x5 RGBA texture with REPEAT + mipmaps on WebGL 2.0 live GPU.
    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nout vec2 vUv;\nvoid main() { vUv = aPos * 0.5 + 0.5; gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs2d = "#version 300 es\nprecision highp float;\nuniform sampler2D uTex;\nin vec2 vUv;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex, vUv * 2.0); }\n";
    let prog2d = build_program(sub, ctx, vs, fs2d, "npot prog");

    var npot: u8[3 * 5 * 4] = [0; 3 * 5 * 4];
    for i in 0..15 {
        npot[i * 4 + 0] = 60;
        npot[i * 4 + 1] = 180;
        npot[i * 4 + 2] = 240;
        npot[i * 4 + 3] = 255;
    }
    let tnpot = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE0);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tnpot);
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA8,
        3,
        5,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        npot[..],
    );
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_WRAP_S, webgl::GL_REPEAT as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_WRAP_T, webgl::GL_REPEAT as! i32);
    webgl::tex_parameteri(
        ctx,
        webgl::GL_TEXTURE_2D,
        webgl::GL_TEXTURE_MIN_FILTER,
        webgl::GL_LINEAR_MIPMAP_LINEAR as! i32,
    );
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_LINEAR as! i32);
    webgl::generate_mipmap(ctx, webgl::GL_TEXTURE_2D);

    webgl::use_program(ctx, prog2d);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog2d, "uTex"), 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    var fb: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, fb[..]), "readback NPOT");
    assert_pixel_rgba(sub, fb[..], 16, 8, 8, 60, 180, 240, 255, "NPOT 3x5 REPEAT+mipmap sampled accurately");

    // 2. Cubemap 6-face upload & directional sampling readback.
    let fs_cube = "#version 300 es\nprecision highp float;\nuniform samplerCube uCube;\nuniform vec3 uDir;\nout vec4 oColor;\nvoid main() { oColor = texture(uCube, uDir); }\n";
    let prog_c = build_program(sub, ctx, vs, fs_cube, "cubemap prog");
    let tcube = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_CUBE_MAP, tcube);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_CUBE_MAP, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_CUBE_MAP, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);

    let faces: u32[6] = [
        webgl::GL_TEXTURE_CUBE_MAP_POSITIVE_X,
        webgl::GL_TEXTURE_CUBE_MAP_NEGATIVE_X,
        webgl::GL_TEXTURE_CUBE_MAP_POSITIVE_Y,
        webgl::GL_TEXTURE_CUBE_MAP_NEGATIVE_Y,
        webgl::GL_TEXTURE_CUBE_MAP_POSITIVE_Z,
        webgl::GL_TEXTURE_CUBE_MAP_NEGATIVE_Z,
    ];
    let colors: u8[24] = [
        255, 0, 0, 255,
        0, 255, 0, 255,
        0, 0, 255, 255,
        255, 255, 0, 255,
        0, 255, 255, 255,
        255, 0, 255, 255,
    ];
    let dirs: f32[18] = [
        1.0, 0.0, 0.0,
        -1.0, 0.0, 0.0,
        0.0, 1.0, 0.0,
        0.0, -1.0, 0.0,
        0.0, 0.0, 1.0,
        0.0, 0.0, -1.0,
    ];
    for f in 0..6 {
        let off = f * 4;
        let face_px: u8[4] = [colors[off + 0], colors[off + 1], colors[off + 2], colors[off + 3]];
        webgl::tex_image_2d(
            ctx,
            faces[f],
            0,
            webgl::GL_RGBA8,
            1,
            1,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            face_px[..],
        );
    }
    webgl::use_program(ctx, prog_c);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog_c, "uCube"), 0);
    let u_dir = webgl::get_uniform_location(ctx, prog_c, "uDir");
    for f in 0..6 {
        let doff = f * 3;
        let coff = f * 4;
        webgl::uniform3f(ctx, u_dir, dirs[doff + 0], dirs[doff + 1], dirs[doff + 2]);
        webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, fb[..]), "readback cubemap face");
        assert_pixel_rgba(
            sub,
            fb[..],
            16,
            8,
            8,
            colors[coff + 0],
            colors[coff + 1],
            colors[coff + 2],
            colors[coff + 3],
            "cubemap face color matches",
        );
    }
    webgl::delete_texture(ctx, tnpot);
    webgl::delete_texture(ctx, tcube);
}

fn verify_live_strided_unpack_2d_and_3d(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nout vec2 vUv;\nvoid main() { vUv = aPos * 0.5 + 0.5; gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs2d = "#version 300 es\nprecision highp float;\nuniform sampler2D uTex;\nin vec2 vUv;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex, vUv); }\n";
    let fs3d = "#version 300 es\nprecision highp float;\nuniform highp sampler3D uTex3D;\nin vec2 vUv;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex3D, vec3(vUv, 0.25)); }\n";
    let prog2d = build_program(sub, ctx, vs, fs2d, "strided 2d prog");
    let prog3d = build_program(sub, ctx, vs, fs3d, "strided 3d prog");

    // 4x4 source image; sub-rect at skip_pixels=1, skip_rows=1, size=2x2:
    //   src(1,1)=(200, 0, 0, 128),   src(2,1)=(0, 200, 0, 128)   -> src row 0 -> premul (100,0,0,128), (0,100,0,128)
    //   src(1,2)=(0, 0, 200, 255),   src(2,2)=(200, 200, 0, 255) -> src row 1 -> premul (0,0,200,255), (200,200,0,255)
    // With UNPACK_FLIP_Y_WEBGL=1 + UNPACK_PREMULTIPLY_ALPHA_WEBGL=1:
    //   tex y=0 (bottom) gets src row 1 -> BL=(0,0,200,255), BR=(200,200,0,255)
    //   tex y=1 (top)    gets src row 0 -> TL=(100,0,0,128), TR=(0,100,0,128)
    var src2d: u8[4 * 4 * 4] = [10; 4 * 4 * 4];
    let p11 = (1 * 4 + 1) * 4;
    src2d[p11 + 0] = 200; src2d[p11 + 1] = 0; src2d[p11 + 2] = 0; src2d[p11 + 3] = 128;
    let p21 = (1 * 4 + 2) * 4;
    src2d[p21 + 0] = 0; src2d[p21 + 1] = 200; src2d[p21 + 2] = 0; src2d[p21 + 3] = 128;
    let p12 = (2 * 4 + 1) * 4;
    src2d[p12 + 0] = 0; src2d[p12 + 1] = 0; src2d[p12 + 2] = 200; src2d[p12 + 3] = 255;
    let p22 = (2 * 4 + 2) * 4;
    src2d[p22 + 0] = 200; src2d[p22 + 1] = 200; src2d[p22 + 2] = 0; src2d[p22 + 3] = 255;

    let t2 = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, t2);
    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 1, webgl::GL_RGBA8, 2, 2);
    webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 1, webgl::GL_RGBA8, 2, 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "live 2D immutable re-storage rejected");
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);

    webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, 4);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_PIXELS, 1);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_ROWS, 1);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL, 1);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL, 1);
    webgl::tex_sub_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, src2d[..]);

    webgl::use_program(ctx, prog2d);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog2d, "uTex"), 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    var fb: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, fb[..]), "readback strided 2D sub_image");
    assert_pixel_rgba(sub, fb[..], 16, 4, 4, 0, 0, 200, 255, "strided 2D BL == (0,0,200,255)");
    assert_pixel_rgba(sub, fb[..], 16, 12, 4, 200, 200, 0, 255, "strided 2D BR == (200,200,0,255)");
    assert_pixel_rgba(sub, fb[..], 16, 4, 12, 100, 0, 0, 128, "strided 2D TL == (100,0,0,128)");
    assert_pixel_rgba(sub, fb[..], 16, 12, 12, 0, 100, 0, 128, "strided 2D TR == (0,100,0,128)");

    // Strided 3D tex_sub_image_3d: 2 slices of 4x4, skip_images=1 so slice 1 is uploaded into slice 0 of 2x2x2 tex.
    var src3d: u8[2 * 4 * 4 * 4] = [20; 2 * 4 * 4 * 4];
    let s1 = 4 * 4 * 4;
    for i in 0..(4 * 4 * 4) {
        src3d[s1 + i] = src2d[i];
    }
    let t3 = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, t3);
    webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 1, webgl::GL_RGBA8, 2, 2, 2);
    webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 1, webgl::GL_RGBA8, 2, 2, 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "live 3D immutable re-storage rejected");
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_3D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_3D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_IMAGE_HEIGHT, 4);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_IMAGES, 1);
    webgl::tex_sub_image_3d(
        ctx,
        webgl::GL_TEXTURE_3D,
        0,
        0,
        0,
        0,
        2,
        2,
        1,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        src3d[..],
    );

    webgl::use_program(ctx, prog3d);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog3d, "uTex3D"), 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, fb[..]), "readback strided 3D sub_image");
    assert_pixel_rgba(sub, fb[..], 16, 4, 4, 0, 0, 200, 255, "strided 3D BL == (0,0,200,255)");
    assert_pixel_rgba(sub, fb[..], 16, 12, 12, 0, 100, 0, 128, "strided 3D TR == (0,100,0,128)");

    webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_IMAGE_HEIGHT, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_PIXELS, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_ROWS, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_IMAGES, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL, 0);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL, 0);
    webgl::delete_texture(ctx, t2);
    webgl::delete_texture(ctx, t3);
}

fn test_live_textures_conformance(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 16, 16) else { return; }
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = bind_fullscreen_quad(ctx, 0);
    verify_live_npot_and_cubemap(sub, ctx);
    verify_live_strided_unpack_2d_and_3d(sub, ctx);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live textures conformance clean");
    webgl::webgl_destroy_context(ctx);
}

// ============================================================================
// 5. Khronos conformance/renderbuffers, FBO completeness & read_pixels
// ============================================================================

fn test_sw_fbo_rbo_readpixels(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_sw_ctx(sub, ctx, 16, 16) else { return; }

    let rbo = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH24_STENCIL8, 16, 16);
    sub.assert_eq(
        webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_WIDTH),
        16,
        "RBO width == 16",
    );
    sub.assert_eq(
        webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_DEPTH_SIZE),
        24,
        "RBO depth bits == 24",
    );
    sub.assert_eq(
        webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_STENCIL_SIZE),
        8,
        "RBO stencil bits == 8",
    );
    webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 16, 16);
    sub.assert_eq(
        webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_SAMPLES),
        4,
        "MSAA RBO samples == 4",
    );
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, 0xDEAD, 16, 16);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad RBO format rejected");
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RGBA8, -1, 16);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "negative RBO dim rejected");

    // read_pixels & PBO validation.
    var small: u8[4]           = [0; 4];
    var full:  u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    webgl::read_pixels(ctx, 0, 0, 2, 2, 0xDEAD, webgl::GL_UNSIGNED_BYTE, full[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "read_pixels bad format rejected");
    webgl::read_pixels(ctx, -1, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, full[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read_pixels negative x allowed per WebGL spec");
    webgl::read_pixels(ctx, 0, 0, -1, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, full[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "read_pixels negative width rejected");
    webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, small[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "read_pixels short buffer rejected");

    let pbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, pbo);
    webgl::buffer_data_alloc(ctx, webgl::GL_PIXEL_PACK_BUFFER, 8, webgl::GL_STREAM_READ);
    webgl::read_pixels(ctx, 0, 0, 1, 1, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, full[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "read_pixels with PBO bound rejected");
    webgl::read_pixels_pbo(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "read_pixels_pbo too small rejected");
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0);
    webgl::read_pixels_pbo(ctx, 0, 0, 1, 1, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "read_pixels_pbo without PBO rejected");

    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "sw fbo/rbo/read_pixels clean");
    webgl::webgl_destroy_context(ctx);
}

fn alloc_rgba8_tex(ctx: webgl::WebGlContext&, w: i32, h: i32) -> u32 {
    let t = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, t);
    var empty: u8[0] = [];
    webgl::tex_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, webgl::GL_RGBA8, w, h, 0, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, empty[..]);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    return t;
}

fn verify_live_fbo_completeness_matrix(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let fbo = webgl::create_framebuffer(ctx);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);

    // 1. Missing attachment.
    sub.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT,
        "empty FBO == INCOMPLETE_MISSING_ATTACHMENT",
    );

    // 2. Zero-dimension renderbuffer attachment -> INCOMPLETE_ATTACHMENT.
    let zero_rbo = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, zero_rbo);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RGBA8, 0, 0);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_RENDERBUFFER, zero_rbo);
    sub.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT,
        "0x0 RBO attachment == INCOMPLETE_ATTACHMENT",
    );

    // 3. Mismatched sample count (4x color RBO + 0x depth RBO) -> INCOMPLETE_MULTISAMPLE.
    let c4 = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, c4);
    webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 16, 16);
    let d0 = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, d0);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH_COMPONENT16, 16, 16);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_RENDERBUFFER, c4);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_DEPTH_ATTACHMENT, webgl::GL_RENDERBUFFER, d0);
    sub.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_INCOMPLETE_MULTISAMPLE,
        "mismatched MSAA samples == INCOMPLETE_MULTISAMPLE",
    );

    // 4. Mismatched dimensions (16x16 color + 32x32 depth): WebGL/ANGLE D3D11 returns
    // INCOMPLETE_DIMENSIONS (0x8CD9), while pure ES3 Vulkan/GL returns COMPLETE.
    let c16 = alloc_rgba8_tex(ctx, 16, 16);
    let d32 = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, d32);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH_COMPONENT16, 32, 32);
    webgl::framebuffer_texture_2d(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_TEXTURE_2D, c16, 0);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_DEPTH_ATTACHMENT, webgl::GL_RENDERBUFFER, d32);
    let mm_status = webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER);
    sub.assert_true(
        mm_status == webgl::GL_FRAMEBUFFER_INCOMPLETE_DIMENSIONS ||
            mm_status == webgl::GL_FRAMEBUFFER_COMPLETE,
        "mismatched dims (16x16 + 32x32) == INCOMPLETE_DIMENSIONS or COMPLETE",
    );

    // 5. Matching dimensions (16x16 color + 16x16 depth) -> COMPLETE.
    let d16 = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, d16);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH_COMPONENT16, 16, 16);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_DEPTH_ATTACHMENT, webgl::GL_RENDERBUFFER, d16);
    sub.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_COMPLETE,
        "matching dims (16x16 + 16x16) == COMPLETE",
    );

    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
    webgl::delete_framebuffer(ctx, fbo);
    webgl::delete_texture(ctx, c16);
    webgl::delete_renderbuffer(ctx, zero_rbo);
    webgl::delete_renderbuffer(ctx, c4);
    webgl::delete_renderbuffer(ctx, d0);
    webgl::delete_renderbuffer(ctx, d32);
    webgl::delete_renderbuffer(ctx, d16);
}

fn verify_live_depth_stencil_and_mrt_msaa_pbo(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nuniform float uZ;\nvoid main() { gl_Position = vec4(aPos, uZ, 1.0); }\n";
    let fs_mrt = "#version 300 es\nprecision highp float;\nuniform vec4 uC0;\nuniform vec4 uC1;\nlayout(location=0) out vec4 o0;\nlayout(location=1) out vec4 o1;\nvoid main() { o0 = uC0; o1 = uC1; }\n";
    let prog = build_program(sub, ctx, vs, fs_mrt, "mrt depth-stencil prog");
    webgl::use_program(ctx, prog);
    let u_z = webgl::get_uniform_location(ctx, prog, "uZ");
    let u_c0 = webgl::get_uniform_location(ctx, prog, "uC0");
    let u_c1 = webgl::get_uniform_location(ctx, prog, "uC1");

    // 1. Depth + Stencil + 2-target MRT FBO.
    let t0 = alloc_rgba8_tex(ctx, 16, 16);
    let t1 = alloc_rgba8_tex(ctx, 16, 16);
    let ds = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, ds);
    webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH24_STENCIL8, 16, 16);

    let fbo = webgl::create_framebuffer(ctx);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
    webgl::framebuffer_texture_2d(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_TEXTURE_2D, t0, 0);
    webgl::framebuffer_texture_2d(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT1, webgl::GL_TEXTURE_2D, t1, 0);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_DEPTH_STENCIL_ATTACHMENT, webgl::GL_RENDERBUFFER, ds);
    sub.assert_eq(webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER), webgl::GL_FRAMEBUFFER_COMPLETE, "MRT+DS FBO complete");

    let bufs: u32[2] = [webgl::GL_COLOR_ATTACHMENT0, webgl::GL_COLOR_ATTACHMENT1];
    webgl::draw_buffers(ctx, bufs[..]);
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear_depth(ctx, 1.0);
    webgl::clear_stencil(ctx, 0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT | webgl::GL_DEPTH_BUFFER_BIT | webgl::GL_STENCIL_BUFFER_BIT);

    // Clear left half stencil to 1 via scissor.
    webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
    webgl::scissor(ctx, 0, 0, 8, 16);
    webgl::clear_stencil(ctx, 1);
    webgl::clear(ctx, webgl::GL_STENCIL_BUFFER_BIT);
    webgl::disable(ctx, webgl::GL_SCISSOR_TEST);

    // Draw fullscreen with stencil == 1 and depth test LESS.
    webgl::enable(ctx, webgl::GL_STENCIL_TEST);
    webgl::stencil_func(ctx, webgl::GL_EQUAL, 1, 0xFF);
    webgl::stencil_op(ctx, webgl::GL_KEEP, webgl::GL_KEEP, webgl::GL_KEEP);
    webgl::enable(ctx, webgl::GL_DEPTH_TEST);
    webgl::depth_func(ctx, webgl::GL_LESS);

    webgl::uniform1f(ctx, u_z, 0.2);
    webgl::uniform4f(ctx, u_c0, 1.0, 0.0, 0.0, 1.0);
    webgl::uniform4f(ctx, u_c1, 0.0, 0.0, 1.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    // Farther quad z=0.8 must be rejected by depth test.
    webgl::uniform1f(ctx, u_z, 0.8);
    webgl::uniform4f(ctx, u_c0, 0.0, 1.0, 0.0, 1.0);
    webgl::uniform4f(ctx, u_c1, 1.0, 1.0, 0.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    webgl::disable(ctx, webgl::GL_STENCIL_TEST);
    webgl::disable(ctx, webgl::GL_DEPTH_TEST);

    var fb: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT0);
    webgl::read_pixels(ctx, 0, 0, 16, 16, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, fb[..]);
    assert_pixel_rgba(sub, fb[..], 16, 4, 8, 255, 0, 0, 255, "MRT0 left stencil=1 + closer depth is red");
    assert_pixel_rgba(sub, fb[..], 16, 12, 8, 0, 0, 0, 255, "MRT0 right stencil=0 untouched black");

    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT1);
    webgl::read_pixels(ctx, 0, 0, 16, 16, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, fb[..]);
    assert_pixel_rgba(sub, fb[..], 16, 4, 8, 0, 0, 255, 255, "MRT1 left stencil=1 is blue");
    assert_pixel_rgba(sub, fb[..], 16, 12, 8, 0, 0, 0, 255, "MRT1 right stencil=0 untouched black");

    // 2. MSAA 4x renderbuffer + blit_framebuffer resolve + PBO readback at non-zero offset.
    let msaa_rbo = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, msaa_rbo);
    webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 16, 16);
    sub.assert_true(
        webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_SAMPLES) >= 4,
        "live MSAA RBO samples >= 4",
    );
    let msaa_fbo = webgl::create_framebuffer(ctx);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, msaa_fbo);
    webgl::framebuffer_renderbuffer(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_RENDERBUFFER, msaa_rbo);
    sub.assert_eq(webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER), webgl::GL_FRAMEBUFFER_COMPLETE, "MSAA FBO complete");

    webgl::uniform1f(ctx, u_z, 0.0);
    webgl::uniform4f(ctx, u_c0, 0.0, 1.0, 0.5, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    // Direct read_pixels on multisampled FBO must fail with INVALID_OPERATION.
    var one_px: u8[4] = [0; 4];
    webgl::read_pixels(ctx, 0, 0, 1, 1, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, one_px[..]);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "direct read_pixels from MSAA FBO rejected");

    // Blit MSAA -> default FBO (0) and read back via PIXEL_PACK_BUFFER at byte offset 16.
    webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, msaa_fbo);
    webgl::bind_framebuffer(ctx, webgl::GL_DRAW_FRAMEBUFFER, 0);
    webgl::blit_framebuffer(ctx, 0, 0, 16, 16, 0, 0, 16, 16, webgl::GL_COLOR_BUFFER_BIT, webgl::GL_NEAREST);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);

    let pbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, pbo);
    webgl::buffer_data_alloc(ctx, webgl::GL_PIXEL_PACK_BUFFER, 64, webgl::GL_STREAM_READ);
    webgl::read_pixels_pbo(ctx, 8, 8, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 16);
    var pbo_out: u8[32] = [0; 32];
    sub.assert_true(webgl::get_buffer_sub_data(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0, pbo_out[..]), "PBO readback ok");
    assert_pixel_rgba(sub, pbo_out[16..32], 2, 0, 0, 0, 255, 128, 255, "MSAA blit + PBO offset=16 matches");
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0);

    webgl::delete_buffer(ctx, pbo);
    webgl::delete_framebuffer(ctx, msaa_fbo);
    webgl::delete_framebuffer(ctx, fbo);
    webgl::delete_renderbuffer(ctx, msaa_rbo);
    webgl::delete_renderbuffer(ctx, ds);
    webgl::delete_texture(ctx, t0);
    webgl::delete_texture(ctx, t1);
}

fn test_live_fbo_rbo_readpixels(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 16, 16) else { return; }
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = bind_fullscreen_quad(ctx, 0);
    verify_live_fbo_completeness_matrix(sub, ctx);
    verify_live_depth_stencil_and_mrt_msaa_pbo(sub, ctx);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live FBO/RBO/PBO clean");
    webgl::webgl_destroy_context(ctx);
}

// ============================================================================
// 6. Khronos conformance2/rendering + sync + query + TFB + context-isolation
// ============================================================================

fn verify_live_rendering_and_restart(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nlayout(location=1) in vec3 aCol;\nout vec3 vCol;\nvoid main() { vCol = aCol; gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nin vec3 vCol;\nout vec4 oColor;\nvoid main() { oColor = vec4(vCol, 1.0); }\n";
    let prog = build_program(sub, ctx, vs, fs, "rendering prog");
    webgl::use_program(ctx, prog);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);

    // 8 vertices: 0..3 left red strip [-1..-0.4], 4..7 right blue strip [0.4..1.0], gap [-0.4..0.4].
    var vbytes: u8[>..] = [];
    pack_f32s(
        [
            -1.0, -1.0, 1.0, 0.0, 0.0,
            -0.4, -1.0, 1.0, 0.0, 0.0,
            -1.0, 1.0, 1.0, 0.0, 0.0,
            -0.4, 1.0, 1.0, 0.0, 0.0,
            0.4, -1.0, 0.0, 0.0, 1.0,
            1.0, -1.0, 0.0, 0.0, 1.0,
            0.4, 1.0, 0.0, 0.0, 1.0,
            1.0, 1.0, 0.0, 0.0, 1.0,
        ],
        vbytes,
    );
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 20, 0);
    webgl::enable_vertex_attrib_array(ctx, 1);
    webgl::vertex_attrib_pointer(ctx, 1, 3, webgl::GL_FLOAT, false, 20, 8);

    // 1. PRIMITIVE_RESTART_FIXED_INDEX separates the two triangle strips with 0xFFFF.
    var ibytes: u8[>..] = [];
    pack_u16s([0, 1, 2, 3, 65535, 4, 5, 6, 7], ibytes);
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ibytes[..], webgl::GL_STATIC_DRAW);

    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::enable(ctx, webgl::GL_PRIMITIVE_RESTART_FIXED_INDEX);
    webgl::draw_elements(ctx, webgl::GL_TRIANGLE_STRIP, 9, webgl::GL_UNSIGNED_SHORT, 0);
    webgl::disable(ctx, webgl::GL_PRIMITIVE_RESTART_FIXED_INDEX);

    var fb: u8[32 * 32 * 4] = [0; 32 * 32 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 32, 32, fb[..]), "readback primitive restart");
    assert_pixel_rgba(sub, fb[..], 32, 4, 16, 255, 0, 0, 255, "restart left strip is red");
    assert_pixel_rgba(sub, fb[..], 32, 16, 16, 0, 0, 0, 255, "restart center gap untouched black");
    assert_pixel_rgba(sub, fb[..], 32, 28, 16, 0, 0, 255, 255, "restart right strip is blue");

    // 2. draw_range_elements bounds & pixel check.
    pack_u16s([0, 1, 2, 1, 3, 2, 4, 5, 6, 5, 7, 6], ibytes);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ibytes[..], webgl::GL_STATIC_DRAW);
    webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 5, 2, 6, webgl::GL_UNSIGNED_SHORT, 0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "draw_range_elements end < start rejected");
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 4, 7, 6, webgl::GL_UNSIGNED_SHORT, 12);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "draw_range_elements right quad ok");
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 32, 32, fb[..]), "readback draw_range_elements");
    assert_pixel_rgba(sub, fb[..], 32, 4, 16, 0, 0, 0, 255, "draw_range_elements left stays black");
    assert_pixel_rgba(sub, fb[..], 32, 28, 16, 0, 0, 255, 255, "draw_range_elements right is blue");

    // 3. draw_elements_instanced + multi_draw_elements_webgl.
    webgl::draw_elements_instanced(ctx, webgl::GL_TRIANGLES, 6, webgl::GL_UNSIGNED_SHORT, 0, 1);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "draw_elements_instanced ok");
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 32, 32, fb[..]), "readback draw_elements_instanced");
    assert_pixel_rgba(sub, fb[..], 32, 4, 16, 255, 0, 0, 255, "draw_elements_instanced drew left red");

    sub.assert_true(webgl::get_extension(ctx, "WEBGL_multi_draw"), "enable WEBGL_multi_draw");
    let bad_counts: i32[1] = [-1];
    let bad_offs:   u64[1] = [0];
    webgl::multi_draw_elements_webgl(ctx, webgl::GL_TRIANGLES, bad_counts[..], webgl::GL_UNSIGNED_SHORT, bad_offs[..], 1);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "multi_draw negative count rejected");

    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    let m_counts: i32[2] = [6, 6];
    let m_offs:   u64[2] = [0, 12];
    webgl::multi_draw_elements_webgl(ctx, webgl::GL_TRIANGLES, m_counts[..], webgl::GL_UNSIGNED_SHORT, m_offs[..], 2);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 32, 32, fb[..]), "readback multi_draw_elements");
    assert_pixel_rgba(sub, fb[..], 32, 4, 16, 255, 0, 0, 255, "multi_draw left red");
    assert_pixel_rgba(sub, fb[..], 32, 28, 16, 0, 0, 255, 255, "multi_draw right blue");
}

fn verify_live_sync_and_queries(sub: lit::T&, ctx: webgl::WebGlContext&) {
    // Sync validation + fence_sync + client_wait_sync + wait_sync.
    sub.assert_eq(webgl::fence_sync(ctx, 0xDEAD, 0), webgl::WEBGL_HANDLE_NONE, "bad sync condition == 0");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad sync condition INVALID_ENUM");
    sub.assert_eq(
        webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 1),
        webgl::WEBGL_HANDLE_NONE,
        "non-zero sync flags == 0",
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "non-zero sync flags INVALID_VALUE");

    let sync = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
    sub.assert_true(webgl::is_sync(ctx, sync), "is_sync true");
    sub.assert_eq(
        webgl::get_sync_parameter(ctx, sync, webgl::GL_OBJECT_TYPE),
        webgl::GL_SYNC_FENCE,
        "sync OBJECT_TYPE == SYNC_FENCE",
    );
    sub.assert_eq(
        webgl::get_sync_parameter(ctx, sync, webgl::GL_SYNC_CONDITION),
        webgl::GL_SYNC_GPU_COMMANDS_COMPLETE,
        "sync CONDITION == GPU_COMMANDS_COMPLETE",
    );
    sub.assert_eq(webgl::get_sync_parameter(ctx, sync, webgl::GL_SYNC_FLAGS), 0, "sync FLAGS == 0");
    webgl::wait_sync(ctx, sync, 0, webgl::GL_TIMEOUT_IGNORED);
    let wres = webgl::client_wait_sync(ctx, sync, webgl::GL_SYNC_FLUSH_COMMANDS_BIT, 1000000000);
    sub.assert_true(
        wres == webgl::GL_ALREADY_SIGNALED || wres == webgl::GL_CONDITION_SATISFIED,
        "client_wait_sync signaled",
    );
    sub.assert_eq(
        webgl::get_sync_parameter(ctx, sync, webgl::GL_SYNC_STATUS),
        webgl::GL_SIGNALED,
        "sync STATUS == SIGNALED",
    );
    webgl::delete_sync(ctx, sync);

    // GL_ANY_SAMPLES_PASSED: visible draw -> != 0, rasterizer-discarded draw -> == 0.
    let q_vis = webgl::create_query(ctx);
    let q_disc = webgl::create_query(ctx);
    webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, q_vis);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    webgl::end_query(ctx, webgl::GL_ANY_SAMPLES_PASSED);

    webgl::enable(ctx, webgl::GL_RASTERIZER_DISCARD);
    webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, q_disc);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    webgl::end_query(ctx, webgl::GL_ANY_SAMPLES_PASSED);
    webgl::disable(ctx, webgl::GL_RASTERIZER_DISCARD);

    webgl::finish(ctx);
    sub.assert_eq(webgl::get_query_parameter(ctx, q_vis, webgl::GL_QUERY_RESULT_AVAILABLE), 1, "q_vis available");
    sub.assert_true(webgl::get_query_parameter(ctx, q_vis, webgl::GL_QUERY_RESULT) != 0, "q_vis passed samples");
    sub.assert_eq(webgl::get_query_parameter(ctx, q_disc, webgl::GL_QUERY_RESULT_AVAILABLE), 1, "q_disc available");
    sub.assert_eq(webgl::get_query_parameter(ctx, q_disc, webgl::GL_QUERY_RESULT), 0, "q_disc 0 samples under discard");
    webgl::delete_query(ctx, q_vis);
    webgl::delete_query(ctx, q_disc);

    // GL_TIME_ELAPSED_EXT (optional if ANGLE backend exposes timer queries).
    if webgl::get_extension(ctx, "EXT_disjoint_timer_query_webgl2") {
        let bits = webgl::get_query_counter_bits_ext(ctx, webgl::GL_TIME_ELAPSED_EXT);
        sub.assert_true(bits >= 0, "TIME_ELAPSED_EXT counter bits >= 0");
        if bits > 0 {
            let qt = webgl::create_query(ctx);
            webgl::begin_query(ctx, webgl::GL_TIME_ELAPSED_EXT, qt);
            webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
            webgl::end_query(ctx, webgl::GL_TIME_ELAPSED_EXT);
            webgl::finish(ctx);
            let _ = webgl::get_query_parameter_u64(ctx, qt, webgl::GL_QUERY_RESULT_AVAILABLE);
            let _ = webgl::get_parameter_bool(ctx, webgl::GL_GPU_DISJOINT_EXT);
            sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "TIME_ELAPSED_EXT query error-free");
            webgl::delete_query(ctx, qt);
        }
    }
}

fn build_tfb_program(
    sub:   lit::T&,
    ctx:   webgl::WebGlContext&,
    mode:  u32,
    label: const u8[:],
) -> u32 {
    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(
        ctx,
        vs,
        "#version 300 es\nlayout(location=0) in float aIn;\nout float vA;\nout float vB;\nvoid main() { vA = aIn + 10.0; vB = aIn * 3.0; gl_Position = vec4(0.0); }\n",
    );
    webgl::shader_source(ctx, fs, "#version 300 es\nprecision highp float;\nout vec4 oColor;\nvoid main() { oColor = vec4(1.0); }\n");
    sub.assert_true(webgl::compile_shader(ctx, vs), label);
    sub.assert_true(webgl::compile_shader(ctx, fs), label);
    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    let varyings: const u8[:][2] = ["vA", "vB"];
    webgl::transform_feedback_varyings(ctx, prog, varyings[..], mode);
    sub.assert_true(webgl::link_program(ctx, prog), label);
    webgl::detach_shader(ctx, prog, vs);
    webgl::detach_shader(ctx, prog, fs);
    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    return prog;
}

fn verify_live_tfb_pause_resume_and_modes(sub: lit::T&, ctx: webgl::WebGlContext&) {
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    var in_bytes: u8[>..] = [];
    pack_f32s([1.0, 2.0, 99.0, 4.0, 5.0], in_bytes);
    let in_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, in_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, in_bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 1, webgl::GL_FLOAT, false, 4, 0);

    let tfb = webgl::create_transform_feedback(ctx);
    webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tfb);

    // 1. Interleaved mode with pause/resume: draw [0..2), pause, draw [2..3) (skipped!), resume, draw [3..5).
    let prog_inter = build_tfb_program(sub, ctx, webgl::GL_INTERLEAVED_ATTRIBS, "TFB interleaved prog");
    var vsz: i32     = 0;
    var vty: u32     = 0;
    var vnm: u8[>..] = [];
    sub.assert_true(webgl::get_transform_feedback_varying(ctx, prog_inter, 0, vsz, vty, vnm), "TFB varying 0 ok");
    sub.assert_true(vsz == 1 && vty == webgl::GL_FLOAT && bytes_equal(vnm[..], "vA"), "TFB varying 0 == vA");
    sub.assert_true(webgl::get_transform_feedback_varying(ctx, prog_inter, 1, vsz, vty, vnm), "TFB varying 1 ok");
    sub.assert_true(vsz == 1 && vty == webgl::GL_FLOAT && bytes_equal(vnm[..], "vB"), "TFB varying 1 == vB");

    let inter_buf = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, inter_buf);
    webgl::buffer_data_alloc(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 32, webgl::GL_DYNAMIC_READ);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, inter_buf);

    webgl::use_program(ctx, prog_inter);
    webgl::enable(ctx, webgl::GL_RASTERIZER_DISCARD);
    webgl::begin_transform_feedback(ctx, webgl::GL_POINTS);
    sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_TRANSFORM_FEEDBACK_ACTIVE), "TFB active == true");
    sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_TRANSFORM_FEEDBACK_PAUSED), "TFB paused == false");
    webgl::draw_arrays(ctx, webgl::GL_POINTS, 0, 2);

    webgl::pause_transform_feedback(ctx);
    sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_TRANSFORM_FEEDBACK_PAUSED), "TFB paused == true");
    webgl::draw_arrays(ctx, webgl::GL_POINTS, 2, 1);

    webgl::resume_transform_feedback(ctx);
    sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_TRANSFORM_FEEDBACK_PAUSED), "TFB resumed");
    webgl::draw_arrays(ctx, webgl::GL_POINTS, 3, 2);
    webgl::end_transform_feedback(ctx);
    sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_TRANSFORM_FEEDBACK_ACTIVE), "TFB ended");
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, 0);

    var raw32: u8[32] = [0; 32];
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, inter_buf);
    sub.assert_true(webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, raw32[..]), "TFB interleaved readback");
    // Expected interleaved pairs for inputs [1, 2, 4, 5]: (11,3), (12,6), (14,12), (15,15)
    let want_inter: f32[8] = [11.0, 3.0, 12.0, 6.0, 14.0, 12.0, 15.0, 15.0];
    for i in 0..8 {
        let val, ok = binary::read_f32le(raw32[..], i * 4);
        sub.assert_true(ok && f32_near(val, want_inter[i]), "TFB interleaved pause/resume float matches");
    }

    // 2. Separate mode capturing vA -> buf0, vB -> buf1.
    let prog_sep = build_tfb_program(sub, ctx, webgl::GL_SEPARATE_ATTRIBS, "TFB separate prog");
    let sep0 = webgl::create_buffer(ctx);
    let sep1 = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, sep0);
    webgl::buffer_data_alloc(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 12, webgl::GL_DYNAMIC_READ);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, sep1);
    webgl::buffer_data_alloc(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 12, webgl::GL_DYNAMIC_READ);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, sep0);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 1, sep1);

    webgl::use_program(ctx, prog_sep);
    webgl::begin_transform_feedback(ctx, webgl::GL_POINTS);
    webgl::draw_arrays(ctx, webgl::GL_POINTS, 0, 3);
    webgl::end_transform_feedback(ctx);
    webgl::disable(ctx, webgl::GL_RASTERIZER_DISCARD);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, 0);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 1, 0);

    var raw_a: u8[12] = [0; 12];
    var raw_b: u8[12] = [0; 12];
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, sep0);
    sub.assert_true(webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, raw_a[..]), "TFB sep0 readback");
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, sep1);
    sub.assert_true(webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, raw_b[..]), "TFB sep1 readback");
    let want_a: f32[3] = [11.0, 12.0, 109.0];
    let want_b: f32[3] = [3.0, 6.0, 297.0];
    for i in 0..3 {
        let va, oka = binary::read_f32le(raw_a[..], i * 4);
        let vb, okb = binary::read_f32le(raw_b[..], i * 4);
        sub.assert_true(oka && f32_near(va, want_a[i]), "TFB separate vA matches");
        sub.assert_true(okb && f32_near(vb, want_b[i]), "TFB separate vB matches");
    }

    webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, 0);
    webgl::delete_transform_feedback(ctx, tfb);
    webgl::delete_buffer(ctx, inter_buf);
    webgl::delete_buffer(ctx, sep0);
    webgl::delete_buffer(ctx, sep1);
    webgl::delete_buffer(ctx, in_vbo);
}

fn test_live_rendering_sync_query_tfb(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx, 32, 32) else { return; }
    verify_live_rendering_and_restart(sub, ctx);
    verify_live_sync_and_queries(sub, ctx);
    verify_live_tfb_pause_resume_and_modes(sub, ctx);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live rendering/sync/query/tfb clean");
    webgl::webgl_destroy_context(ctx);
}

fn test_live_multi_context_isolation(sub: lit::T&) {
    var ctx_a = webgl::WebGlContext { .. };
    var ctx_b = webgl::WebGlContext { .. };
    guard open_live_ctx(sub, ctx_a, 32, 32) else { return; }
    guard open_live_ctx(sub, ctx_b, 48, 48) else {
        webgl::webgl_destroy_context(ctx_a);
        return;
    }

    // Interleave state mutations & clears between ctx_a and ctx_b.
    webgl::clear_color(ctx_a, 1.0, 0.0, 0.0, 1.0);
    webgl::clear_color(ctx_b, 0.0, 0.0, 1.0, 1.0);
    webgl::clear(ctx_a, webgl::GL_COLOR_BUFFER_BIT);
    webgl::clear(ctx_b, webgl::GL_COLOR_BUFFER_BIT);

    // Enable scissor ONLY on ctx_b and clear a green square in its center.
    webgl::enable(ctx_b, webgl::GL_SCISSOR_TEST);
    webgl::scissor(ctx_b, 16, 16, 16, 16);
    webgl::clear_color(ctx_b, 0.0, 1.0, 0.0, 1.0);
    webgl::clear(ctx_b, webgl::GL_COLOR_BUFFER_BIT);

    // Verify independent state isolation.
    sub.assert_false(webgl::is_enabled(ctx_a, webgl::GL_SCISSOR_TEST), "ctx_a scissor remains false");
    sub.assert_true(webgl::is_enabled(ctx_b, webgl::GL_SCISSOR_TEST), "ctx_b scissor remains true");
    var vp_a: i32[4] = [0; 4];
    var vp_b: i32[4] = [0; 4];
    let _ = webgl::get_parameter_iv(ctx_a, webgl::GL_VIEWPORT, vp_a[..]);
    let _ = webgl::get_parameter_iv(ctx_b, webgl::GL_VIEWPORT, vp_b[..]);
    sub.assert_true(vp_a[2] == 32 && vp_a[3] == 32, "ctx_a viewport 32x32");
    sub.assert_true(vp_b[2] == 48 && vp_b[3] == 48, "ctx_b viewport 48x48");

    // Verify independent framebuffers.
    var fb_a: u8[32 * 32 * 4] = [0; 32 * 32 * 4];
    var fb_b: u8[48 * 48 * 4] = [0; 48 * 48 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx_a, 0, 0, 32, 32, fb_a[..]), "readback ctx_a");
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx_b, 0, 0, 48, 48, fb_b[..]), "readback ctx_b");
    assert_pixel_rgba(sub, fb_a[..], 32, 16, 16, 255, 0, 0, 255, "ctx_a pixel red");
    assert_pixel_rgba(sub, fb_b[..], 48, 24, 24, 0, 255, 0, 255, "ctx_b center scissored green");
    assert_pixel_rgba(sub, fb_b[..], 48, 4, 4, 0, 0, 255, 255, "ctx_b corner blue");

    // Destroy ctx_a and confirm ctx_b continues rendering cleanly with its own program/VBO.
    sub.assert_eq(webgl::get_error(ctx_a), webgl::GL_NO_ERROR, "ctx_a error-free");
    webgl::webgl_destroy_context(ctx_a);

    let vs = "#version 300 es\nlayout(location=0) in vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nout vec4 oColor;\nvoid main() { oColor = vec4(1.0, 1.0, 0.0, 1.0); }\n";
    let prog_b = build_program(sub, ctx_b, vs, fs, "ctx_b post-destroy prog");
    webgl::use_program(ctx_b, prog_b);
    let vao_b = webgl::create_vertex_array(ctx_b);
    webgl::bind_vertex_array(ctx_b, vao_b);
    let _ = bind_fullscreen_quad(ctx_b, 0);
    webgl::draw_arrays(ctx_b, webgl::GL_TRIANGLES, 0, 6);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx_b, 0, 0, 48, 48, fb_b[..]), "readback ctx_b post-destroy");
    assert_pixel_rgba(sub, fb_b[..], 48, 24, 24, 255, 255, 0, 255, "ctx_b drew yellow inside scissor after ctx_a destroyed");
    assert_pixel_rgba(sub, fb_b[..], 48, 4, 4, 0, 0, 255, 255, "ctx_b outside scissor still blue");

    sub.assert_eq(webgl::get_error(ctx_b), webgl::GL_NO_ERROR, "ctx_b error-free");
    webgl::webgl_destroy_context(ctx_b);
}

fn main() {
    var runner = lit::new_runner("WebGL 1.0/2.0 Khronos Conformance Stand", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. [SW] Khronos gl-initial-state & gl-enum-tests", test_sw_initial_state_and_enums);
    lit::run_case(runner, "2. [Live] Khronos gl-initial-state & gl-enum-tests", test_live_initial_state_and_enums);
    lit::run_case(runner, "3. [SW] Khronos conformance/buffers & conformance2/buffers", test_sw_buffers_conformance);
    lit::run_case(runner, "4. [Live] Khronos conformance/buffers & GPU Readback", test_live_buffers_conformance);
    lit::run_case(runner, "5. [SW] Khronos conformance/glsl, uniforms & precision", test_sw_glsl_and_uniforms);
    lit::run_case(runner, "6. [Live] Khronos conformance/glsl3, uniforms & precision", test_live_glsl_and_uniforms);
    lit::run_case(runner, "7. [SW] Khronos conformance/textures Storage & Validation", test_sw_textures_conformance);
    lit::run_case(
        runner,
        "8. [Live] Khronos conformance/textures NPOT, Cubemap & Strided Unpack",
        test_live_textures_conformance,
    );
    lit::run_case(runner, "9. [SW] Khronos conformance/renderbuffers & read_pixels", test_sw_fbo_rbo_readpixels);
    lit::run_case(
        runner,
        "10. [Live] Khronos FBO Completeness, Depth+Stencil, MRT, MSAA & PBO",
        test_live_fbo_rbo_readpixels,
    );
    lit::run_case(
        runner,
        "11. [Live] Khronos Rendering, Primitive Restart, Sync, Query & TFB",
        test_live_rendering_sync_query_tfb,
    );
    lit::run_case(
        runner,
        "12. [Live] Khronos Multi-Context Isolation (2 ANGLE Contexts)",
        test_live_multi_context_isolation,
    );
    let ok = lit::finish(runner);
    assert(ok);
}
