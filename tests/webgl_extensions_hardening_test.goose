// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Browser-grade WebGL hardening & extensions integration suite.
// Exercises WebGlContextAttributes (MSAA default FBO, alpha=false, depth/stencil,
// preserve_drawing_buffer + webgl_end_frame), explicit WebGlAnglePlatform.D3D11,
// CPU pixel unpack transforms (UNPACK_FLIP_Y_WEBGL & UNPACK_PREMULTIPLY_ALPHA_WEBGL)
// for 2D and 3D textures, draw feedback-loop & EBO max-index VBO bounds sandboxing,
// and browser extensions (EXT_texture_filter_anisotropic, WEBGL_debug_renderer_info,
// WEBGL_lose_context, KHR_parallel_shader_compile, WEBGL_multi_draw,
// EXT_disjoint_timer_query_webgl2) on both SoftwareNull and live ANGLE GPU.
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
    t.assert_true(ok, label);
}

fn str_contains(haystack: const u8[:], needle: const u8[:]) -> bool {
    if needle.len == 0 || needle.len > haystack.len { return false; }
    let limit = haystack.len - needle.len + 1;
    for i in 0..limit {
        var matched = true;
        for j in 0..needle.len {
            if haystack[i + j] != needle[j] {
                matched = false;
                break;
            }
        }
        if matched { return true; }
    }
    return false;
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
    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    return prog;
}

fn open_live_angle_ex(
    t:        lit::T&,
    ctx:      webgl::WebGlContext&,
    w:        u32,
    h:        u32,
    attrs:    webgl::WebGlContextAttributes,
    platform: webgl::WebGlAnglePlatform,
) -> bool {
    if !webgl::webgl_probe_angle(ANGLE_LIB_DIR) {
        lit::skip(t, "vendor/angle DLLs absent");
        return false;
    }
    let err = webgl::webgl_create_context(
        ctx,
        w,
        h,
        webgl::WebGlBackend.AutoAngle,
        webgl::WebGlLimits { .. },
        ANGLE_LIB_DIR,
        attrs,
        platform,
    );
    t.assert_true(err == webgl::WebGlError.Ok, "create live ANGLE context");
    t.assert_true(
        ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3,
        "live ANGLE active backend is GLES3",
    );
    return err == webgl::WebGlError.Ok;
}

fn test_sw_attrs_and_end_frame(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    let attrs = webgl::WebGlContextAttributes {
        alpha:                   false,
        depth:                   true,
        stencil:                 false,
        antialias:               false,
        premultiplied_alpha:     true,
        preserve_drawing_buffer: false,
    };
    sub.assert_true(
        webgl::webgl_create_context(
            ctx,
            8,
            8,
            webgl::WebGlBackend.SoftwareNull,
            webgl::WebGlLimits { .. },
            "",
            attrs,
        ) == webgl::WebGlError.Ok,
        "create sw context with custom attrs",
    );
    let got_attrs = webgl::get_context_attributes(ctx);
    sub.assert_false(got_attrs.alpha, "attrs.alpha == false");
    sub.assert_true(got_attrs.depth, "attrs.depth == true");
    sub.assert_false(got_attrs.stencil, "attrs.stencil == false");
    sub.assert_false(got_attrs.preserve_drawing_buffer, "attrs.preserve_drawing_buffer == false");

    webgl::clear_color(ctx, 0.25, 0.5, 0.75, 0.1);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    var px: u8[8 * 8 * 4] = [0; 8 * 8 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 8, 8, px[..]), "readback alpha=false");
    assert_pixel_rgba(sub, px[..], 8, 4, 4, 64, 128, 191, 255, "alpha=false forces 255");

    // webgl_end_frame clears default buffer while preserving clear_color, scissor & color_mask.
    webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
    webgl::scissor(ctx, 0, 0, 2, 2);
    webgl::color_mask(ctx, false, true, true, true);
    webgl::webgl_end_frame(ctx);

    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 8, 8, px[..]), "readback after end_frame");
    assert_pixel_rgba(sub, px[..], 8, 4, 4, 0, 0, 0, 255, "end_frame cleared unmasked/unscissored");
    sub.assert_true(webgl::is_enabled(ctx, webgl::GL_SCISSOR_TEST), "scissor preserved after end_frame");
    var cc: f32[4] = [0.0; 4];
    sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_COLOR_CLEAR_VALUE, cc[..]), 4, "clear color query");
    sub.assert_true(cc[0] > 0.24 && cc[0] < 0.26, "clear_color r preserved");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no error on sw attrs/end_frame");
    webgl::webgl_destroy_context(ctx);
}

fn test_sw_sandbox_feedback_and_ebo(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    sub.assert_true(
        webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) == webgl::WebGlError.Ok,
        "create sw sandbox ctx",
    );
    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(
        ctx,
        vs,
        "#version 300 es\nin vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n",
    );
    webgl::shader_source(
        ctx,
        fs,
        "#version 300 es\nprecision mediump float;\nuniform sampler2D uTex;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex, vec2(0.5)); }\n",
    );
    sub.assert_true(webgl::compile_shader(ctx, vs), "compile feedback vs");
    sub.assert_true(webgl::compile_shader(ctx, fs), "compile feedback fs");
    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    sub.assert_true(webgl::link_program(ctx, prog), "link feedback prog");
    webgl::use_program(ctx, prog);
    let u_loc = webgl::get_uniform_location(ctx, prog, "uTex");
    sub.assert_true(u_loc >= 0, "sampler uniform loc");
    webgl::uniform1i(ctx, u_loc, 1);

    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    var vbytes: u8[>..] = [];
    pack_f32s([-1.0, -1.0, 1.0, -1.0, 0.0, 1.0], vbytes);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    // Feedback loop via sampler array unit 1 attached to active FBO.
    let fbo = webgl::create_framebuffer(ctx);
    let tex_a = webgl::create_texture(ctx);
    let tex_b = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE1);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex_a);
    var tex_px: u8[4 * 4 * 4] = [255; 4 * 4 * 4];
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
        tex_px[..],
    );
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
    webgl::framebuffer_texture_2d(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_COLOR_ATTACHMENT0,
        webgl::GL_TEXTURE_2D,
        tex_a,
        0,
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "clean before feedback draw");

    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "feedback loop via active sampler unit rejected",
    );

    // Swap unit 1 to unrelated texture -> draw succeeds.
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex_b);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "non-loop draw succeeds");

    // EBO max-index VBO bounds & primitive restart checks.
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    var idx_oob: u8[>..] = [];
    pack_u16s([0, 1, 5], idx_oob);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, idx_oob[..], webgl::GL_STATIC_DRAW);
    webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 3, webgl::GL_UNSIGNED_SHORT, 0);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "EBO index 5 out of 3-vertex VBO bounds rejected",
    );

    var idx_restart: u8[>..] = [];
    pack_u16s([0, 1, 65535], idx_restart);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, idx_restart[..], webgl::GL_STATIC_DRAW);
    webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 3, webgl::GL_UNSIGNED_SHORT, 0);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "0xFFFF rejected without primitive restart",
    );
    webgl::enable(ctx, webgl::GL_PRIMITIVE_RESTART_FIXED_INDEX);
    webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 3, webgl::GL_UNSIGNED_SHORT, 0);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_NO_ERROR,
        "0xFFFF skipped when primitive restart enabled",
    );

    // Instanced divisor VBO check.
    let inst_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, inst_vbo);
    var inst_bytes: u8[>..] = [];
    pack_f32s([0.0, 0.5], inst_bytes);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, inst_bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 1);
    webgl::vertex_attrib_pointer(ctx, 1, 1, webgl::GL_FLOAT, false, 4, 0);
    webgl::vertex_attrib_divisor(ctx, 1, 1);

    var idx_ok: u8[>..] = [];
    pack_u16s([0, 1, 2], idx_ok);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, idx_ok[..], webgl::GL_STATIC_DRAW);
    webgl::draw_elements_instanced(ctx, webgl::GL_TRIANGLES, 3, webgl::GL_UNSIGNED_SHORT, 0, 3);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "instanced draw exceeding divisor VBO rejected",
    );
    webgl::draw_elements_instanced(ctx, webgl::GL_TRIANGLES, 3, webgl::GL_UNSIGNED_SHORT, 0, 2);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_NO_ERROR,
        "instanced draw within divisor VBO accepted",
    );

    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    webgl::webgl_destroy_context(ctx);
}

fn test_sw_extensions_and_context_loss(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    sub.assert_true(
        webgl::webgl_create_context(ctx, 16, 16, webgl::WebGlBackend.SoftwareNull) == webgl::WebGlError.Ok,
        "create sw extensions ctx",
    );
    sub.assert_true(webgl::webgl_extensions_ready(), "extensions bridge ready");

    var exts: u8[>..] = [];
    sub.assert_true(webgl::get_supported_extensions(ctx, exts), "get_supported_extensions");
    sub.assert_true(
        str_contains(exts[..], "EXT_texture_filter_anisotropic"),
        "lists anisotropic ext",
    );
    sub.assert_true(str_contains(exts[..], "WEBGL_lose_context"), "lists lose_context ext");
    sub.assert_true(str_contains(exts[..], "WEBGL_multi_draw"), "lists multi_draw ext");
    sub.assert_true(
        str_contains(exts[..], "KHR_parallel_shader_compile"),
        "lists parallel_shader_compile ext",
    );
    sub.assert_true(
        str_contains(exts[..], "EXT_disjoint_timer_query_webgl2"),
        "lists disjoint_timer_query ext",
    );

    // Extension-gated queries fail with GL_INVALID_ENUM before get_extension.
    let _ = webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "aniso max gated");
    var s: u8[>..] = [];
    sub.assert_false(
        webgl::get_parameter_str(ctx, webgl::GL_UNMASKED_VENDOR_WEBGL, s),
        "unmasked vendor gated",
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "unmasked vendor error");
    let _ = webgl::get_parameter_bool(ctx, webgl::GL_GPU_DISJOINT_EXT);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "gpu disjoint gated");

    let tex = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
    let _ = webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "tex aniso getter gated");
    webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT, 4.0);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "tex aniso setter gated");

    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let _ = webgl::get_shader_parameter(ctx, vs, webgl::GL_COMPLETION_STATUS_KHR);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "shader completion gated");

    // Enable EXT_texture_filter_anisotropic.
    sub.assert_true(webgl::get_extension(ctx, "EXT_texture_filter_anisotropic"), "enable aniso");
    sub.assert_eq(
        webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT),
        16.0,
        "sw max anisotropy == 16.0",
    );
    webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT, 8.0);
    sub.assert_eq(
        webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT),
        8.0,
        "tex max anisotropy == 8.0",
    );
    webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT, 0.5);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "aniso < 1.0 rejected");

    let smp = webgl::create_sampler(ctx);
    webgl::sampler_parameterf(ctx, smp, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT, 4.0);
    sub.assert_eq(
        webgl::get_sampler_parameter_f32(ctx, smp, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT),
        4.0,
        "sampler max anisotropy == 4.0",
    );

    // Enable WEBGL_debug_renderer_info & KHR_parallel_shader_compile.
    sub.assert_true(webgl::get_extension(ctx, "WEBGL_debug_renderer_info"), "enable debug renderer");
    sub.assert_true(
        webgl::get_parameter_str(ctx, webgl::GL_UNMASKED_VENDOR_WEBGL, s),
        "unmasked vendor ok",
    );
    sub.assert_true(s.len > 0, "unmasked vendor non-empty");
    sub.assert_true(
        webgl::get_parameter_str(ctx, webgl::GL_UNMASKED_RENDERER_WEBGL, s),
        "unmasked renderer ok",
    );
    sub.assert_true(s.len > 0, "unmasked renderer non-empty");

    sub.assert_true(webgl::get_extension(ctx, "KHR_parallel_shader_compile"), "enable parallel compile");
    sub.assert_eq(
        webgl::get_shader_parameter(ctx, vs, webgl::GL_COMPLETION_STATUS_KHR),
        1,
        "sw shader completion == 1",
    );

    // Enable EXT_disjoint_timer_query_webgl2.
    let q = webgl::create_query(ctx);
    webgl::query_counter_ext(ctx, q, webgl::GL_TIMESTAMP_EXT);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "query_counter gated");

    sub.assert_true(
        webgl::get_extension(ctx, "EXT_disjoint_timer_query_webgl2"),
        "enable disjoint timer query",
    );
    sub.assert_eq(
        webgl::get_query_counter_bits_ext(ctx, webgl::GL_TIMESTAMP_EXT),
        64,
        "sw timestamp counter bits == 64",
    );
    sub.assert_eq(
        webgl::get_query_counter_bits_ext(ctx, webgl::GL_TIME_ELAPSED_EXT),
        64,
        "sw time_elapsed counter bits == 64",
    );
    sub.assert_eq(
        webgl::get_query(ctx, webgl::GL_TIME_ELAPSED_EXT, webgl::GL_QUERY_COUNTER_BITS_EXT),
        64,
        "get_query QUERY_COUNTER_BITS_EXT == 64",
    );
    webgl::query_counter_ext(ctx, q, webgl::GL_TIMESTAMP_EXT);
    sub.assert_eq(
        webgl::get_query_parameter_u64(ctx, q, webgl::GL_QUERY_RESULT_AVAILABLE),
        1,
        "sw timestamp available",
    );
    sub.assert_true(
        webgl::get_query_parameter_u64(ctx, q, webgl::GL_QUERY_RESULT) > 0,
        "sw timestamp result > 0",
    );
    let q2 = webgl::create_query(ctx);
    webgl::begin_query(ctx, webgl::GL_TIME_ELAPSED_EXT, q2);
    webgl::end_query(ctx, webgl::GL_TIME_ELAPSED_EXT);
    sub.assert_eq(
        webgl::get_query_parameter_u64(ctx, q2, webgl::GL_QUERY_RESULT_AVAILABLE),
        1,
        "sw time_elapsed available",
    );
    sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_GPU_DISJOINT_EXT), "sw gpu_disjoint false");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "clean before lose_context");

    // WEBGL_lose_context lifecycle.
    webgl::lose_context(ctx);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "lose_context gated");
    sub.assert_false(webgl::is_context_lost(ctx), "not lost before extension");

    sub.assert_true(webgl::get_extension(ctx, "WEBGL_lose_context"), "enable lose_context");
    webgl::lose_context(ctx);
    sub.assert_true(webgl::is_context_lost(ctx), "context is lost");
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_CONTEXT_LOST_WEBGL,
        "first get_error returns CONTEXT_LOST_WEBGL",
    );
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_NO_ERROR,
        "second get_error returns NO_ERROR while lost",
    );
    sub.assert_eq(webgl::create_buffer(ctx), webgl::WEBGL_HANDLE_NONE, "create_buffer no-op while lost");
    sub.assert_false(webgl::is_texture(ctx, tex), "is_texture false while lost");
    sub.assert_true(
        webgl::webgl_resize(ctx, 32, 32) == webgl::WebGlError.ContextLost,
        "resize returns ContextLost while lost",
    );

    sub.assert_true(webgl::restore_context(ctx), "restore_context succeeds");
    sub.assert_false(webgl::is_context_lost(ctx), "context restored");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no error after restore");
    sub.assert_eq(ctx.width, 16, "width preserved after restore");
    sub.assert_eq(ctx.height, 16, "height preserved after restore");
    sub.assert_false(ctx.ext_lose_context, "extensions reset after restore");
    webgl::webgl_destroy_context(ctx);
}

fn test_live_msaa_d3d11_and_end_frame(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    let msaa_attrs = webgl::WebGlContextAttributes {
        alpha:                   true,
        depth:                   true,
        stencil:                 true,
        antialias:               true,
        premultiplied_alpha:     true,
        preserve_drawing_buffer: false,
    };
    guard open_live_angle_ex(
        sub,
        ctx,
        16,
        16,
        msaa_attrs,
        webgl::WebGlAnglePlatform.D3D11,
    ) else { return; }

    let prog = build_program(
        sub,
        ctx,
        "#version 300 es\nlayout(location=0) in vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n",
        "#version 300 es\nprecision mediump float;\nout vec4 oColor;\nvoid main() { oColor = vec4(0.0, 1.0, 0.0, 1.0); }\n",
        "msaa solid green prog",
    );
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    var verts: u8[>..] = [];
    pack_f32s([-1.0, -1.0, 3.0, -1.0, -1.0, 3.0], verts);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, verts[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    webgl::use_program(ctx, prog);
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT | webgl::GL_DEPTH_BUFFER_BIT | webgl::GL_STENCIL_BUFFER_BIT);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);

    var px: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "msaa resolve readback");
    assert_pixel_rgba(sub, px[..], 16, 8, 8, 0, 255, 0, 255, "msaa green pixel resolved");

    // Resize MSAA default FBO and redraw.
    sub.assert_true(webgl::webgl_resize(ctx, 24, 24) == webgl::WebGlError.Ok, "resize msaa ctx");
    webgl::viewport(ctx, 0, 0, 24, 24);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    var px24: u8[24 * 24 * 4] = [0; 24 * 24 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 24, 24, px24[..]), "msaa readback after resize");
    assert_pixel_rgba(sub, px24[..], 24, 12, 12, 0, 255, 0, 255, "msaa green pixel after resize");

    // webgl_end_frame clears full MSAA default buffer even with scissor & color mask active,
    // and restores user state cleanly.
    webgl::clear_color(ctx, 0.0, 0.0, 1.0, 1.0);
    webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
    webgl::scissor(ctx, 0, 0, 4, 4);
    webgl::color_mask(ctx, false, false, true, true);
    webgl::webgl_end_frame(ctx);

    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 24, 24, px24[..]), "readback after live end_frame");
    assert_pixel_rgba(sub, px24[..], 24, 12, 12, 0, 0, 0, 0, "live end_frame cleared center to transparent");

    // Subsequent clear must still honor restored scissor (0,0,4,4) and clear_color (0,0,1,1).
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 24, 24, px24[..]), "readback after restored clear");
    assert_pixel_rgba(sub, px24[..], 24, 1, 1, 0, 0, 255, 255, "restored scissor & clear_color applied inside");
    assert_pixel_rgba(sub, px24[..], 24, 12, 12, 0, 0, 0, 0, "restored scissor protected outside");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no error in live msaa/end_frame");
    webgl::webgl_destroy_context(ctx);

    // Separate live context with alpha=false, depth=false, stencil=false, antialias=false, preserve=true.
    var ctx2 = webgl::WebGlContext { .. };
    let opaque_attrs = webgl::WebGlContextAttributes {
        alpha:                   false,
        depth:                   false,
        stencil:                 false,
        antialias:               false,
        premultiplied_alpha:     true,
        preserve_drawing_buffer: true,
    };
    guard open_live_angle_ex(
        sub,
        ctx2,
        8,
        8,
        opaque_attrs,
        webgl::WebGlAnglePlatform.Auto,
    ) else { return; }
    webgl::clear_color(ctx2, 1.0, 0.0, 0.0, 0.25);
    webgl::clear(ctx2, webgl::GL_COLOR_BUFFER_BIT);
    var px8: u8[8 * 8 * 4] = [0; 8 * 8 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx2, 0, 0, 8, 8, px8[..]), "live opaque readback");
    assert_pixel_rgba(sub, px8[..], 8, 4, 4, 255, 0, 0, 255, "live alpha=false forces alpha 255");
    webgl::webgl_end_frame(ctx2);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx2, 0, 0, 8, 8, px8[..]), "live preserve readback");
    assert_pixel_rgba(sub, px8[..], 8, 4, 4, 255, 0, 0, 255, "preserve_drawing_buffer keeps pixels");
    sub.assert_eq(webgl::get_error(ctx2), webgl::GL_NO_ERROR, "no error in live opaque ctx");
    webgl::webgl_destroy_context(ctx2);
}

fn test_live_cpu_unpack_2d_and_3d(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_angle_ex(
        sub,
        ctx,
        16,
        16,
        webgl::WebGlContextAttributes { antialias: false, .. },
        webgl::WebGlAnglePlatform.Auto,
    ) else { return; }

    let prog2d = build_program(
        sub,
        ctx,
        "#version 300 es\nlayout(location=0) in vec2 aPos;\nout vec2 vUv;\nvoid main() { vUv = aPos * 0.5 + 0.5; gl_Position = vec4(aPos, 0.0, 1.0); }\n",
        "#version 300 es\nprecision mediump float;\nuniform sampler2D uTex;\nin vec2 vUv;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex, vUv); }\n",
        "unpack 2d prog",
    );
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    var quad: u8[>..] = [];
    pack_f32s([-1.0, -1.0, 1.0, -1.0, -1.0, 1.0, 1.0, 1.0], quad);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, quad[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    // 2x2 RGBA texture: row 0 = (200, 100, 50, 128), row 1 = (40, 80, 200, 255).
    // With UNPACK_FLIP_Y_WEBGL=1 + UNPACK_PREMULTIPLY_ALPHA_WEBGL=1:
    //   y=0 (bottom UV) -> row 1 premul = (40, 80, 200, 255)
    //   y=1 (top UV)    -> row 0 premul = (100, 50, 25, 128)
    let tex2d = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE0);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex2d);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL, 1);
    webgl::pixel_storei(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL, 1);
    let raw2d: u8[16] = [
        200, 100, 50, 128, 200, 100, 50, 128,
        40, 80, 200, 255, 40, 80, 200, 255,
    ];
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA,
        2,
        2,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        raw2d[..],
    );

    webgl::use_program(ctx, prog2d);
    let loc2d = webgl::get_uniform_location(ctx, prog2d, "uTex");
    webgl::uniform1i(ctx, loc2d, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLE_STRIP, 0, 4);

    var px: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback 2d unpack");
    assert_pixel_rgba(sub, px[..], 16, 4, 3, 40, 80, 200, 255, "2d flip_y bottom row");
    assert_pixel_rgba(sub, px[..], 16, 4, 12, 100, 50, 25, 128, "2d flip_y + premul top row");

    // 3D texture unpack: 2x2x2 RGBA with flip_y + premultiply_alpha per 2D slice.
    let prog3d = build_program(
        sub,
        ctx,
        "#version 300 es\nlayout(location=0) in vec2 aPos;\nout vec2 vUv;\nvoid main() { vUv = aPos * 0.5 + 0.5; gl_Position = vec4(aPos, 0.0, 1.0); }\n",
        "#version 300 es\nprecision mediump float;\nuniform highp sampler3D uTex3D;\nuniform float uSlice;\nin vec2 vUv;\nout vec4 oColor;\nvoid main() { oColor = texture(uTex3D, vec3(vUv, uSlice)); }\n",
        "unpack 3d prog",
    );
    let tex3d = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, tex3d);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_3D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_3D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    let raw3d: u8[32] = [
        // Slice 0: row 0 = (200, 0, 0, 128) -> premul (100, 0, 0, 128); row 1 = (0, 200, 0, 255)
        200, 0, 0, 128, 200, 0, 0, 128,
        0, 200, 0, 255, 0, 200, 0, 255,
        // Slice 1: row 0 = (0, 0, 200, 128) -> premul (0, 0, 100, 128); row 1 = (200, 200, 0, 255)
        0, 0, 200, 128, 0, 0, 200, 128,
        200, 200, 0, 255, 200, 200, 0, 255,
    ];
    webgl::tex_image_3d(
        ctx,
        webgl::GL_TEXTURE_3D,
        0,
        webgl::GL_RGBA8,
        2,
        2,
        2,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        raw3d[..],
    );
    webgl::use_program(ctx, prog3d);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog3d, "uTex3D"), 0);
    webgl::uniform1f(ctx, webgl::get_uniform_location(ctx, prog3d, "uSlice"), 0.75);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLE_STRIP, 0, 4);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback 3d unpack");
    assert_pixel_rgba(sub, px[..], 16, 4, 3, 200, 200, 0, 255, "3d slice 1 flip_y bottom");
    assert_pixel_rgba(sub, px[..], 16, 4, 12, 0, 0, 100, 128, "3d slice 1 flip_y + premul top");

    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no error in live unpack 2d/3d");
    webgl::webgl_destroy_context(ctx);
}

fn test_live_extensions_and_multi_draw(sub: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    guard open_live_angle_ex(
        sub,
        ctx,
        16,
        16,
        webgl::WebGlContextAttributes { antialias: false, .. },
        webgl::WebGlAnglePlatform.Auto,
    ) else { return; }

    // Extensions probe + WEBGL_debug_renderer_info + KHR_parallel_shader_compile + anisotropic.
    var exts: u8[>..] = [];
    sub.assert_true(webgl::get_supported_extensions(ctx, exts), "live get_supported_extensions");
    sub.assert_true(str_contains(exts[..], "WEBGL_lose_context"), "live lists lose_context");
    sub.assert_true(str_contains(exts[..], "WEBGL_multi_draw"), "live lists multi_draw");

    sub.assert_true(webgl::get_extension(ctx, "WEBGL_debug_renderer_info"), "live enable debug renderer");
    var renderer: u8[>..] = [];
    sub.assert_true(
        webgl::get_parameter_str(ctx, webgl::GL_UNMASKED_RENDERER_WEBGL, renderer),
        "live unmasked renderer",
    );
    sub.assert_true(renderer.len > 0, "live unmasked renderer non-empty");

    if webgl::get_extension(ctx, "EXT_texture_filter_anisotropic") {
        let max_aniso = webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT);
        sub.assert_true(max_aniso >= 1.0, "live max anisotropy >= 1.0");
        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        let req = if max_aniso >= 4.0 { 4.0 as f32 } else { max_aniso };
        webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT, req);
        sub.assert_eq(
            webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_ANISOTROPY_EXT),
            req,
            "live tex anisotropy stored",
        );
    }

    if webgl::get_extension(ctx, "KHR_parallel_shader_compile") {
        let sh = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        webgl::shader_source(ctx, sh, "#version 300 es\nvoid main() { gl_Position = vec4(0.0); }\n");
        let _ = webgl::compile_shader(ctx, sh);
        let status = webgl::get_shader_parameter(ctx, sh, webgl::GL_COMPLETION_STATUS_KHR);
        sub.assert_true(status == 0 || status == 1, "live completion status bool");
        webgl::delete_shader(ctx, sh);
    }

    // WEBGL_multi_draw: render two separate quads (left red, right blue) in a single multi_draw call.
    let prog = build_program(
        sub,
        ctx,
        "#version 300 es\nlayout(location=0) in vec2 aPos;\nlayout(location=1) in vec3 aCol;\nout vec3 vCol;\nvoid main() { vCol = aCol; gl_Position = vec4(aPos, 0.0, 1.0); }\n",
        "#version 300 es\nprecision mediump float;\nin vec3 vCol;\nout vec4 oColor;\nvoid main() { oColor = vec4(vCol, 1.0); }\n",
        "multi_draw prog",
    );
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    var vdata: u8[>..] = [];
    // Vertices 0..2: left-half red triangle; vertices 3..5: right-half blue triangle.
    pack_f32s(
        [
            -1.0, -1.0, 1.0, 0.0, 0.0,
            0.0, -1.0, 1.0, 0.0, 0.0,
            -0.5, 1.0, 1.0, 0.0, 0.0,
            0.0, -1.0, 0.0, 0.0, 1.0,
            1.0, -1.0, 0.0, 0.0, 1.0,
            0.5, 1.0, 0.0, 0.0, 1.0,
        ],
        vdata,
    );
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vdata[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 20, 0);
    webgl::enable_vertex_attrib_array(ctx, 1);
    webgl::vertex_attrib_pointer(ctx, 1, 3, webgl::GL_FLOAT, false, 20, 8);
    webgl::use_program(ctx, prog);

    let firsts: i32[2] = [0, 3];
    let counts: i32[2] = [3, 3];
    // Must fail before enabling WEBGL_multi_draw.
    webgl::multi_draw_arrays_webgl(ctx, webgl::GL_TRIANGLES, firsts[..], counts[..], 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "multi_draw gated");

    sub.assert_true(webgl::get_extension(ctx, "WEBGL_multi_draw"), "live enable multi_draw");
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::multi_draw_arrays_webgl(ctx, webgl::GL_TRIANGLES, firsts[..], counts[..], 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "multi_draw_arrays_webgl ok");

    var px: u8[16 * 16 * 4] = [0; 16 * 16 * 4];
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback multi_draw_arrays");
    assert_pixel_rgba(sub, px[..], 16, 4, 2, 255, 0, 0, 255, "multi_draw_arrays left red");
    assert_pixel_rgba(sub, px[..], 16, 12, 2, 0, 0, 255, 255, "multi_draw_arrays right blue");

    // multi_draw_elements_webgl & multi_draw_*_instanced_webgl.
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    var idata: u8[>..] = [];
    pack_u16s([0, 1, 2, 3, 4, 5], idata);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, idata[..], webgl::GL_STATIC_DRAW);
    let offsets: u64[2] = [0, 6];
    let icounts: i32[2] = [1, 1];

    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::multi_draw_elements_webgl(ctx, webgl::GL_TRIANGLES, counts[..], webgl::GL_UNSIGNED_SHORT, offsets[..], 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "multi_draw_elements_webgl ok");
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "readback multi_draw_elements");
    assert_pixel_rgba(sub, px[..], 16, 4, 2, 255, 0, 0, 255, "multi_draw_elements left red");
    assert_pixel_rgba(sub, px[..], 16, 12, 2, 0, 0, 255, 255, "multi_draw_elements right blue");

    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::multi_draw_arrays_instanced_webgl(ctx, webgl::GL_TRIANGLES, firsts[..], counts[..], icounts[..], 2);
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "multi_draw_arrays_instanced ok");

    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::multi_draw_elements_instanced_webgl(
        ctx,
        webgl::GL_TRIANGLES,
        counts[..],
        webgl::GL_UNSIGNED_SHORT,
        offsets[..],
        icounts[..],
        2,
    );
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "multi_draw_elements_instanced ok");
    sub.assert_true(
        webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]),
        "readback multi_draw_elements_instanced",
    );
    assert_pixel_rgba(sub, px[..], 16, 4, 2, 255, 0, 0, 255, "multi_draw_elements_instanced left red");
    assert_pixel_rgba(sub, px[..], 16, 12, 2, 0, 0, 255, 255, "multi_draw_elements_instanced right blue");

    // Live ANGLE sampler-array feedback-loop check (`uniform sampler2D uArr[2]` with `uArr[1]` = unit 1).
    let arr_prog = build_program(
        sub,
        ctx,
        "#version 300 es\nlayout(location=0) in vec2 aPos;\nvoid main() { gl_Position = vec4(aPos, 0.0, 1.0); }\n",
        "#version 300 es\nprecision mediump float;\nuniform sampler2D uArr[2];\nout vec4 oColor;\nvoid main() { oColor = texture(uArr[0], vec2(0.5)) + texture(uArr[1], vec2(0.5)); }\n",
        "live sampler array feedback prog",
    );
    webgl::use_program(ctx, arr_prog);
    let arr_loc1 = webgl::get_uniform_location(ctx, arr_prog, "uArr[1]");
    sub.assert_true(arr_loc1 >= 0, "live uArr[1] uniform loc");
    webgl::uniform1i(ctx, arr_loc1, 1);
    let fb = webgl::create_framebuffer(ctx);
    let fb_tex = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE1);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, fb_tex);
    var fb_px: u8[4 * 4 * 4] = [255; 4 * 4 * 4];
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
        fb_px[..],
    );
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fb);
    webgl::framebuffer_texture_2d(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_COLOR_ATTACHMENT0,
        webgl::GL_TEXTURE_2D,
        fb_tex,
        0,
    );
    webgl::multi_draw_arrays_webgl(ctx, webgl::GL_TRIANGLES, firsts[..], counts[..], 2);
    sub.assert_eq(
        webgl::get_error(ctx),
        webgl::GL_INVALID_OPERATION,
        "live sampler array feedback loop rejected on multi_draw",
    );
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, 0);
    webgl::active_texture(ctx, webgl::GL_TEXTURE0);

    // Optional live EXT_disjoint_timer_query_webgl2 check.
    if webgl::get_extension(ctx, "EXT_disjoint_timer_query_webgl2") {
        let elapsed_bits = webgl::get_query_counter_bits_ext(ctx, webgl::GL_TIME_ELAPSED_EXT);
        sub.assert_true(elapsed_bits >= 0, "live time_elapsed counter bits >= 0");
        let _ = webgl::get_parameter_bool(ctx, webgl::GL_GPU_DISJOINT_EXT);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live gpu_disjoint query ok");
        let ts_bits = webgl::get_query_counter_bits_ext(ctx, webgl::GL_TIMESTAMP_EXT);
        if ts_bits > 0 {
            let tq = webgl::create_query(ctx);
            webgl::query_counter_ext(ctx, tq, webgl::GL_TIMESTAMP_EXT);
            webgl::finish(ctx);
            let _ = webgl::get_query_parameter_u64(ctx, tq, webgl::GL_QUERY_RESULT_AVAILABLE);
            sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live timestamp query ok");
            webgl::delete_query(ctx, tq);
        }
    }

    // Live WEBGL_lose_context -> restore_context -> fresh GPU render.
    sub.assert_true(webgl::get_extension(ctx, "WEBGL_lose_context"), "live enable lose_context");
    webgl::lose_context(ctx);
    sub.assert_true(webgl::is_context_lost(ctx), "live context lost");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_CONTEXT_LOST_WEBGL, "live CONTEXT_LOST_WEBGL once");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live NO_ERROR second call");
    sub.assert_true(webgl::restore_context(ctx), "live restore_context ok");
    sub.assert_false(webgl::is_context_lost(ctx), "live context active again");
    webgl::clear_color(ctx, 0.0, 1.0, 1.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 16, 16, px[..]), "live readback post-restore");
    assert_pixel_rgba(sub, px[..], 16, 8, 8, 0, 255, 255, 255, "live cyan pixel post-restore");
    sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "live post-restore clean");
    webgl::webgl_destroy_context(ctx);
}

fn main() {
    var runner = lit::new_runner("WebGL Extensions & Hardening Suite", lit::Verbosity.Verbose);
    lit::run_case(
        runner,
        "1. SoftwareNull Context Attributes, alpha=false & webgl_end_frame",
        test_sw_attrs_and_end_frame,
    );
    lit::run_case(
        runner,
        "2. SoftwareNull Draw Feedback Loop & EBO Index Bounds Sandbox",
        test_sw_sandbox_feedback_and_ebo,
    );
    lit::run_case(
        runner,
        "3. SoftwareNull Extensions & WEBGL_lose_context Lifecycle",
        test_sw_extensions_and_context_loss,
    );
    lit::run_case(
        runner,
        "4. Live ANGLE D3D11 MSAA Default FBO, alpha=false & webgl_end_frame",
        test_live_msaa_d3d11_and_end_frame,
    );
    lit::run_case(
        runner,
        "5. Live ANGLE CPU Pixel Unpack Transforms (2D & 3D)",
        test_live_cpu_unpack_2d_and_3d,
    );
    lit::run_case(
        runner,
        "6. Live ANGLE Extensions, WEBGL_multi_draw & Lose/Restore Context",
        test_live_extensions_and_multi_draw,
    );
    let ok = lit::finish(runner);
    assert(ok);
}
