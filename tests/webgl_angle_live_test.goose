// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Live ANGLE GPU / OpenGL ES 3.0 end-to-end integration test suite.
// Exercises real GPU shader compilation, rasterization, textures + samplers,
// offscreen FBO + MRT + blit, WebGL 2.0 instancing/UBO/buffer readback/queries/
// fence sync, transform feedback, default-FBO WebGL2 ops, blending/scissor,
// and context resize on live ANGLE DLLs in vendor/angle/.
// Gracefully skips only if vendor/angle/ is absent.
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
    return diff <= 1;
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

fn open_live_angle(t: lit::T&, ctx: webgl::WebGlContext&, w: u32, h: u32) -> bool {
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
    );
    t.assert_true(err == webgl::WebGlError.Ok, "ANGLE context created");
    t.assert_true(
        ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3 ||
            ctx.active_backend == webgl::WebGlActiveBackend.AngleGles2,
        "live ANGLE backend active",
    );
    return err == webgl::WebGlError.Ok;
}

fn build_program(
    t:      lit::T&,
    ctx:    webgl::WebGlContext&,
    vs_src: const u8[:],
    fs_src: const u8[:],
) -> u32 {
    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, vs_src);
    webgl::shader_source(ctx, fs, fs_src);
    let vs_ok = webgl::compile_shader(ctx, vs);
    if !vs_ok {
        var log: u8[>..] = [];
        let _ = webgl::get_shader_info_log(ctx, vs, log);
        print("VS compile log: ", log[..]);
    }
    let fs_ok = webgl::compile_shader(ctx, fs);
    if !fs_ok {
        var log: u8[>..] = [];
        let _ = webgl::get_shader_info_log(ctx, fs, log);
        print("FS compile log: ", log[..]);
    }
    t.assert_true(vs_ok, "vertex shader compiled on ANGLE");
    t.assert_true(fs_ok, "fragment shader compiled on ANGLE");

    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    let linked = webgl::link_program(ctx, prog);
    if !linked {
        var plog: u8[>..] = [];
        let _ = webgl::get_program_info_log(ctx, prog, plog);
        print("Program link log: ", plog[..]);
    }
    t.assert_true(linked, "program linked on ANGLE");
    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    return prog;
}

fn bytes_equal(a: const u8[:], b: const u8[:]) -> bool {
    if a.len != b.len { return false; }
    for i in a.len {
        if a[i] != b[i] { return false; }
    }
    return true;
}

fn make_fullscreen_quad_vbo(ctx: webgl::WebGlContext&) -> u32 {
    var verts: f32[12] = [
        -1.0, -1.0, 1.0, -1.0, 1.0, 1.0,
        -1.0, -1.0, 1.0, 1.0, -1.0, 1.0,
    ];
    var vbytes: u8[>..] = [];
    pack_f32s(verts[..], vbytes);
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    return vbo;
}

fn test_gpu_info_and_shaders(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }

    var vendor:   u8[>..] = [];
    var renderer: u8[>..] = [];
    var version:  u8[>..] = [];
    var glsl:     u8[>..] = [];
    var exts:     u8[>..] = [];

    t.assert_true(webgl::get_parameter_str(ctx, webgl::GL_VENDOR, vendor), "GL_VENDOR");
    t.assert_true(webgl::get_parameter_str(ctx, webgl::GL_RENDERER, renderer), "GL_RENDERER");
    t.assert_true(webgl::get_parameter_str(ctx, webgl::GL_VERSION, version), "GL_VERSION");
    t.assert_true(
        webgl::get_parameter_str(ctx, webgl::GL_SHADING_LANGUAGE_VERSION, glsl),
        "GL_SHADING_LANGUAGE_VERSION",
    );
    t.assert_true(webgl::get_supported_extensions(ctx, exts), "get_supported_extensions");

    t.assert_true(vendor.len > 0, "vendor non-empty");
    t.assert_false(bytes_equal(vendor[..], "goose-webgl"), "not software vendor");
    t.assert_true(renderer.len > 0, "renderer non-empty");
    t.assert_true(version.len > 0, "version non-empty");
    t.assert_true(glsl.len > 0, "glsl version non-empty");
    t.assert_true(exts.len > 0, "extensions non-empty");

    t.assert_true(
        webgl::get_parameter_i32(ctx, webgl::GL_MAX_TEXTURE_SIZE) >= 2048,
        "GPU max texture size >= 2048",
    );
    t.assert_true(
        webgl::get_parameter_i32(ctx, webgl::GL_MAX_VERTEX_ATTRIBS) >= 16,
        "GPU max vertex attribs >= 16",
    );

    // Broken shader fails compilation and returns a non-empty ANGLE log.
    let bad_vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    webgl::shader_source(ctx, bad_vs, "void main() { nonexistent_symbol = 123; }");
    t.assert_false(webgl::compile_shader(ctx, bad_vs), "broken GLSL rejected by ANGLE");
    var bad_log: u8[>..] = [];
    t.assert_true(webgl::get_shader_info_log(ctx, bad_vs, bad_log), "bad shader log ok");
    t.assert_true(bad_log.len > 0, "ANGLE compiler returned diagnostic");
    webgl::delete_shader(ctx, bad_vs);

    // GLSL ES 1.00 compile, link & active attrib/uniform reflection.
    let vs100 = "attribute vec2 a_pos; uniform mat4 u_mvp; void main() { gl_Position = u_mvp * vec4(a_pos, 0.0, 1.0); }";
    let fs100 = "precision mediump float; uniform vec4 u_tint; void main() { gl_FragColor = u_tint; }";
    let prog1 = build_program(t, ctx, vs100, fs100);
    t.assert_eq(
        webgl::get_program_parameter(ctx, prog1, webgl::GL_LINK_STATUS),
        1,
        "ES 1.00 LINK_STATUS == 1",
    );
    t.assert_true(webgl::get_attrib_location(ctx, prog1, "a_pos") >= 0, "a_pos located");
    t.assert_true(webgl::get_uniform_location(ctx, prog1, "u_mvp") >= 0, "u_mvp located");
    t.assert_true(webgl::get_uniform_location(ctx, prog1, "u_tint") >= 0, "u_tint located");

    var asize: i32     = 0;
    var atype: u32     = 0;
    var aname: u8[>..] = [];
    t.assert_true(
        webgl::get_active_attrib(ctx, prog1, 0, asize, atype, aname),
        "get_active_attrib(0) ok",
    );
    t.assert_eq(asize, 1, "active attrib size == 1");
    t.assert_eq(atype, webgl::GL_FLOAT_VEC2, "active attrib type == FLOAT_VEC2");
    t.assert_true(bytes_equal(aname[..], "a_pos"), "active attrib name == a_pos");

    var usize: i32     = 0;
    var utype: u32     = 0;
    var uname: u8[>..] = [];
    t.assert_true(
        webgl::get_active_uniform(ctx, prog1, 0, usize, utype, uname),
        "get_active_uniform(0) ok",
    );
    t.assert_true(usize == 1 && uname.len > 0, "active uniform 0 valid");
    t.assert_true(
        webgl::get_active_uniform(ctx, prog1, 1, usize, utype, uname),
        "get_active_uniform(1) ok",
    );
    t.assert_true(usize == 1 && uname.len > 0, "active uniform 1 valid");
    webgl::delete_program(ctx, prog1);

    // GLSL ES 3.00 shader reflection on AngleGles3.
    if ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3 {
        let vs300 = "#version 300 es\nin vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n";
        let fs300 = "#version 300 es\nprecision highp float;\nout vec4 out_color;\nvoid main() { out_color = vec4(1.0); }\n";
        let prog3 = build_program(t, ctx, vs300, fs300);
        t.assert_eq(
            webgl::get_frag_data_location(ctx, prog3, "out_color"),
            0,
            "ES 3.00 frag data location == 0",
        );
        webgl::delete_program(ctx, prog3);
    }

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after info/shaders");
    webgl::webgl_destroy_context(ctx);
}

fn test_quad_triangle_rasterization(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }

    let vs = "attribute vec2 a_pos; uniform mat4 u_mvp; void main() { gl_Position = u_mvp * vec4(a_pos, 0.0, 1.0); }";
    let fs = "precision mediump float; uniform vec4 u_color; void main() { gl_FragColor = u_color; }";
    let prog = build_program(t, ctx, vs, fs);
    webgl::use_program(ctx, prog);

    let a_pos = webgl::get_attrib_location(ctx, prog, "a_pos");
    let u_mvp = webgl::get_uniform_location(ctx, prog, "u_mvp");
    let u_color = webgl::get_uniform_location(ctx, prog, "u_color");
    t.assert_true(a_pos >= 0 && u_mvp >= 0 && u_color >= 0, "locations resolved");

    // Clear to blue background.
    webgl::clear_color(ctx, 0.0, 0.0, 1.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);

    // Indexed quad covering [-1..1] scaled by 0.5 -> center [16..48, 16..48].
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);

    var quad_v: f32[8]  = [-1.0, -1.0, 1.0, -1.0, 1.0, 1.0, -1.0, 1.0];
    var vbytes: u8[>..] = [];
    pack_f32s(quad_v[..], vbytes);
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);

    var quad_i: u16[6]  = [0, 1, 2, 0, 2, 3];
    var ibytes: u8[>..] = [];
    pack_u16s(quad_i[..], ibytes);
    let ebo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
    webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ibytes[..], webgl::GL_STATIC_DRAW);

    let loc_u32 = a_pos as! u32;
    webgl::enable_vertex_attrib_array(ctx, loc_u32);
    webgl::vertex_attrib_pointer(ctx, loc_u32, 2, webgl::GL_FLOAT, false, 8, 0);

    var scale_half: f32[16] = [
        0.5, 0.0, 0.0, 0.0,
        0.0, 0.5, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0,
    ];
    webgl::uniform_matrix4fv(ctx, u_mvp, false, scale_half[..]);
    webgl::uniform4f(ctx, u_color, 0.0, 1.0, 0.0, 1.0);
    webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 6, webgl::GL_UNSIGNED_SHORT, 0);

    var fb: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, fb[..]), "readback quad");
    assert_pixel_rgba(t, fb[..], 64, 32, 32, 0, 255, 0, 255, "center inside scaled quad is green");
    assert_pixel_rgba(t, fb[..], 64, 4, 4, 0, 0, 255, 255, "bottom-left outside quad is blue");
    assert_pixel_rgba(t, fb[..], 64, 60, 60, 0, 0, 255, 255, "top-right outside quad is blue");

    // Draw a red triangle in the top-left corner via draw_arrays and identity matrix.
    var tri_v: f32[6] = [-1.0, 1.0, -1.0, 0.0, 0.0, 1.0];
    pack_f32s(tri_v[..], vbytes);
    let tri_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, tri_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::vertex_attrib_pointer(ctx, loc_u32, 2, webgl::GL_FLOAT, false, 8, 0);

    var ident: f32[16] = [
        1.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0,
    ];
    webgl::uniform_matrix4fv(ctx, u_mvp, false, ident[..]);
    webgl::uniform4f(ctx, u_color, 1.0, 0.0, 0.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);

    var fb2: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    webgl::read_pixels(ctx, 0, 0, 64, 64, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, fb2[..]);
    assert_pixel_rgba(t, fb2[..], 64, 4, 60, 255, 0, 0, 255, "top-left triangle is red");
    assert_pixel_rgba(t, fb2[..], 64, 32, 32, 0, 255, 0, 255, "center quad remains green");
    assert_pixel_rgba(t, fb2[..], 64, 60, 4, 0, 0, 255, 255, "bottom-right remains blue");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after rasterization");
    webgl::webgl_destroy_context(ctx);
}

fn test_texture_2d_and_sampler(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }

    let vs = "attribute vec2 a_pos; attribute vec2 a_uv; varying vec2 v_uv; void main() { v_uv = a_uv; gl_Position = vec4(a_pos, 0.0, 1.0); }";
    let fs = "precision mediump float; uniform sampler2D u_tex; varying vec2 v_uv; void main() { gl_FragColor = texture2D(u_tex, v_uv); }";
    let prog = build_program(t, ctx, vs, fs);
    webgl::use_program(ctx, prog);

    let a_pos = webgl::get_attrib_location(ctx, prog, "a_pos") as! u32;
    let a_uv = webgl::get_attrib_location(ctx, prog, "a_uv") as! u32;
    let u_tex = webgl::get_uniform_location(ctx, prog, "u_tex");

    // Interleaved (x, y, u, v) fullscreen quad.
    var verts: f32[24] = [
        -1.0, -1.0, 0.0, 0.0,
        1.0, -1.0, 1.0, 0.0,
        1.0, 1.0, 1.0, 1.0,
        -1.0, -1.0, 0.0, 0.0,
        1.0, 1.0, 1.0, 1.0,
        -1.0, 1.0, 0.0, 1.0,
    ];
    var vbytes: u8[>..] = [];
    pack_f32s(verts[..], vbytes);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, a_pos);
    webgl::vertex_attrib_pointer(ctx, a_pos, 2, webgl::GL_FLOAT, false, 16, 0);
    webgl::enable_vertex_attrib_array(ctx, a_uv);
    webgl::vertex_attrib_pointer(ctx, a_uv, 2, webgl::GL_FLOAT, false, 16, 8);

    // 2x2 RGBA texture: BL=Red, BR=Green, TL=Blue, TR=Yellow.
    var texels: u8[16] = [
        255, 0, 0, 255, 0, 255, 0, 255,
        0, 0, 255, 255, 255, 255, 0, 255,
    ];
    let tex = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE0);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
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
        texels[..],
    );
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_LINEAR as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_LINEAR as! i32);

    // Bind a WebGL 2.0 sampler overriding filtering to NEAREST + CLAMP_TO_EDGE.
    if ctx.active_backend == webgl::WebGlActiveBackend.AngleGles3 {
        let smp = webgl::create_sampler(ctx);
        webgl::sampler_parameteri(ctx, smp, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
        webgl::sampler_parameteri(ctx, smp, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
        webgl::sampler_parameteri(ctx, smp, webgl::GL_TEXTURE_WRAP_S, webgl::GL_CLAMP_TO_EDGE as! i32);
        webgl::sampler_parameteri(ctx, smp, webgl::GL_TEXTURE_WRAP_T, webgl::GL_CLAMP_TO_EDGE as! i32);
        webgl::bind_sampler(ctx, 0, smp);
    } else {
        webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
        webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    }

    webgl::uniform1i(ctx, u_tex, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    var fb: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, fb[..]), "readback textured quad");
    assert_pixel_rgba(t, fb[..], 64, 16, 16, 255, 0, 0, 255, "BL quadrant sampled red");
    assert_pixel_rgba(t, fb[..], 64, 48, 16, 0, 255, 0, 255, "BR quadrant sampled green");
    assert_pixel_rgba(t, fb[..], 64, 16, 48, 0, 0, 255, 255, "TL quadrant sampled blue");
    assert_pixel_rgba(t, fb[..], 64, 48, 48, 255, 255, 0, 255, "TR quadrant sampled yellow");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after texture sampling");
    webgl::webgl_destroy_context(ctx);
}

fn alloc_rgba8_tex(ctx: webgl::WebGlContext&, w: i32, h: i32) -> u32 {
    let tex = webgl::create_texture(ctx);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
    var empty: u8[0] = [];
    webgl::tex_image_2d(
        ctx,
        webgl::GL_TEXTURE_2D,
        0,
        webgl::GL_RGBA,
        w,
        h,
        0,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        empty[..],
    );
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    return tex;
}

fn test_offscreen_fbo_mrt_and_blit(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }
    if ctx.active_backend != webgl::WebGlActiveBackend.AngleGles3 {
        webgl::webgl_destroy_context(ctx);
        return;
    }

    let tex0 = alloc_rgba8_tex(ctx, 64, 64);
    let tex1 = alloc_rgba8_tex(ctx, 64, 64);
    let fbo = webgl::create_framebuffer(ctx);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
    webgl::framebuffer_texture_2d(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_COLOR_ATTACHMENT0,
        webgl::GL_TEXTURE_2D,
        tex0,
        0,
    );
    webgl::framebuffer_texture_2d(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_COLOR_ATTACHMENT1,
        webgl::GL_TEXTURE_2D,
        tex1,
        0,
    );
    t.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_COMPLETE,
        "MRT FBO complete",
    );

    var bufs: u32[2] = [webgl::GL_COLOR_ATTACHMENT0, webgl::GL_COLOR_ATTACHMENT1];
    webgl::draw_buffers(ctx, bufs[..]);

    var c0: f32[4] = [1.0, 0.2, 0.0, 1.0];
    var c1: f32[4] = [0.0, 0.6, 1.0, 1.0];
    webgl::clear_bufferfv(ctx, webgl::GL_COLOR, 0, c0[..]);
    webgl::clear_bufferfv(ctx, webgl::GL_COLOR, 1, c1[..]);

    var px: u8[16] = [0; 16];
    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT0);
    webgl::read_pixels(ctx, 10, 10, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
    assert_pixel_rgba(t, px[..], 2, 0, 0, 255, 51, 0, 255, "att0 cleared via clear_bufferfv");

    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT1);
    webgl::read_pixels(ctx, 10, 10, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
    assert_pixel_rgba(t, px[..], 2, 0, 0, 0, 153, 255, 255, "att1 cleared via clear_bufferfv");

    // Render with a 2-output MRT ES 3.00 shader.
    let vs = "#version 300 es\nin vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nlayout(location = 0) out vec4 o0;\nlayout(location = 1) out vec4 o1;\nvoid main() { o0 = vec4(0.5, 0.0, 1.0, 1.0); o1 = vec4(0.0, 1.0, 1.0, 1.0); }\n";
    let prog = build_program(t, ctx, vs, fs);
    webgl::use_program(ctx, prog);
    let a_pos = webgl::get_attrib_location(ctx, prog, "a_pos") as! u32;
    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = make_fullscreen_quad_vbo(ctx);
    webgl::enable_vertex_attrib_array(ctx, a_pos);
    webgl::vertex_attrib_pointer(ctx, a_pos, 2, webgl::GL_FLOAT, false, 8, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT0);
    webgl::read_pixels(ctx, 32, 32, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
    assert_pixel_rgba(t, px[..], 2, 0, 0, 128, 0, 255, 255, "MRT shader wrote purple to att0");

    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT1);
    webgl::read_pixels(ctx, 32, 32, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
    assert_pixel_rgba(t, px[..], 2, 0, 0, 0, 255, 255, 255, "MRT shader wrote cyan to att1");

    // Blit att1 from user FBO into default offscreen FBO (handle 0).
    webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
    webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT1);
    webgl::bind_framebuffer(ctx, webgl::GL_DRAW_FRAMEBUFFER, 0);
    webgl::blit_framebuffer(
        ctx,
        0,
        0,
        64,
        64,
        0,
        0,
        64,
        64,
        webgl::GL_COLOR_BUFFER_BIT,
        webgl::GL_NEAREST,
    );

    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
    var def_px: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    t.assert_true(
        webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, def_px[..]),
        "readback default FBO after blit",
    );
    assert_pixel_rgba(t, def_px[..], 64, 32, 32, 0, 255, 255, 255, "blitted cyan reached default FBO");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after FBO/MRT/blit");
    webgl::webgl_destroy_context(ctx);
}

fn test_webgl2_instancing_and_buffers(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }
    if ctx.active_backend != webgl::WebGlActiveBackend.AngleGles3 {
        webgl::webgl_destroy_context(ctx);
        return;
    }

    // 1. Instanced rendering: 2 side-by-side quads with per-instance offset & color.
    let vs = "#version 300 es\nlayout(location=0) in vec2 a_pos;\nlayout(location=1) in vec2 a_off;\nlayout(location=2) in vec4 a_col;\nout vec4 v_col;\nvoid main() { v_col = a_col; gl_Position = vec4(a_pos + a_off, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nin vec4 v_col;\nout vec4 out_color;\nvoid main() { out_color = v_col; }\n";
    let prog = build_program(t, ctx, vs, fs);
    webgl::use_program(ctx, prog);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);

    // Unit half-width quad [0..1] x [-1..1].
    var quad:  f32[12] = [0.0, -1.0, 1.0, -1.0, 1.0, 1.0, 0.0, -1.0, 1.0, 1.0, 0.0, 1.0];
    var bytes: u8[>..] = [];
    pack_f32s(quad[..], bytes);
    let pos_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, pos_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    // Instance offsets: (-1, 0) left half, (0, 0) right half.
    var offs: f32[4] = [-1.0, 0.0, 0.0, 0.0];
    pack_f32s(offs[..], bytes);
    let off_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, off_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 1);
    webgl::vertex_attrib_pointer(ctx, 1, 2, webgl::GL_FLOAT, false, 8, 0);
    webgl::vertex_attrib_divisor(ctx, 1, 1);

    // Instance colors: red, green.
    var cols: f32[8] = [1.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0];
    pack_f32s(cols[..], bytes);
    let col_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, col_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 2);
    webgl::vertex_attrib_pointer(ctx, 2, 4, webgl::GL_FLOAT, false, 16, 0);
    webgl::vertex_attrib_divisor(ctx, 2, 1);

    webgl::draw_arrays_instanced(ctx, webgl::GL_TRIANGLES, 0, 6, 2);

    var fb: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, fb[..]), "readback instanced");
    assert_pixel_rgba(t, fb[..], 64, 16, 32, 255, 0, 0, 255, "instance 0 left half is red");
    assert_pixel_rgba(t, fb[..], 64, 48, 32, 0, 255, 0, 255, "instance 1 right half is green");

    // 2. GPU copy_buffer_sub_data + real glMapBufferRange get_buffer_sub_data.
    let src_b = webgl::create_buffer(ctx);
    let dst_b = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, src_b);
    webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, dst_b);
    var src_data: u8[16] = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160];
    webgl::buffer_data(ctx, webgl::GL_COPY_READ_BUFFER, src_data[..], webgl::GL_STATIC_DRAW);
    webgl::buffer_data_alloc(ctx, webgl::GL_COPY_WRITE_BUFFER, 16, webgl::GL_DYNAMIC_READ);
    webgl::copy_buffer_sub_data(
        ctx,
        webgl::GL_COPY_READ_BUFFER,
        webgl::GL_COPY_WRITE_BUFFER,
        4,
        2,
        8,
    );

    var out_b: u8[16] = [0xFF; 16];
    t.assert_true(
        webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_WRITE_BUFFER, 0, out_b[..]),
        "GPU get_buffer_sub_data ok",
    );
    t.assert_eq(out_b[0], 0, "dst[0] zero");
    t.assert_eq(out_b[2], 50, "dst[2] == 50");
    t.assert_eq(out_b[9], 120, "dst[9] == 120");
    t.assert_eq(out_b[10], 0, "dst[10] zero");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after instancing/buffers");
    webgl::webgl_destroy_context(ctx);
}

fn test_webgl2_ubo_query_sync_and_resize(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 32, 32) { return; }
    if ctx.active_backend != webgl::WebGlActiveBackend.AngleGles3 {
        webgl::webgl_destroy_context(ctx);
        return;
    }

    let vs = "#version 300 es\nlayout(location=0) in vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n";
    let fs = "#version 300 es\nprecision highp float;\nlayout(std140) uniform ColorBlock { vec4 u_color; };\nout vec4 out_color;\nvoid main() { out_color = u_color; }\n";
    let prog = build_program(t, ctx, vs, fs);
    webgl::use_program(ctx, prog);

    let blk = webgl::get_uniform_block_index(ctx, prog, "ColorBlock");
    t.assert_true(blk != webgl::GL_INVALID_INDEX, "ColorBlock found");
    webgl::uniform_block_binding(ctx, prog, blk, 0);

    var ubo_vals:  f32[4]  = [0.2, 0.8, 0.4, 1.0];
    var ubo_bytes: u8[>..] = [];
    pack_f32s(ubo_vals[..], ubo_bytes);
    let ubo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_UNIFORM_BUFFER, ubo);
    webgl::buffer_data(ctx, webgl::GL_UNIFORM_BUFFER, ubo_bytes[..], webgl::GL_STATIC_DRAW);
    webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 0, ubo);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = make_fullscreen_quad_vbo(ctx);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    // Occlusion query around draw.
    let q = webgl::create_query(ctx);
    t.assert_true(q != 0, "query created");
    webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, q);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    webgl::end_query(ctx, webgl::GL_ANY_SAMPLES_PASSED);

    // Fence sync + client_wait_sync.
    let sync = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
    t.assert_true(sync != 0, "fence_sync created");
    let wait_res = webgl::client_wait_sync(
        ctx,
        sync,
        webgl::GL_SYNC_FLUSH_COMMANDS_BIT,
        1000000000,
    );
    t.assert_true(
        wait_res == webgl::GL_ALREADY_SIGNALED || wait_res == webgl::GL_CONDITION_SATISFIED,
        "client_wait_sync signaled on GPU",
    );
    t.assert_eq(
        webgl::get_sync_parameter(ctx, sync, webgl::GL_SYNC_STATUS),
        webgl::GL_SIGNALED,
        "sync status == GL_SIGNALED",
    );

    webgl::finish(ctx);
    t.assert_eq(
        webgl::get_query_parameter(ctx, q, webgl::GL_QUERY_RESULT_AVAILABLE),
        1,
        "query result available after finish",
    );
    t.assert_true(
        webgl::get_query_parameter(ctx, q, webgl::GL_QUERY_RESULT) != 0,
        "occlusion query reported passed samples",
    );

    var fb32: u8[32 * 32 * 4] = [0; 32 * 32 * 4];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 32, 32, fb32[..]), "readback UBO draw");
    assert_pixel_rgba(t, fb32[..], 32, 16, 16, 51, 204, 102, 255, "UBO color rendered");

    // Resize to 128x96 and draw immediately without re-binding program/VAO/UBO.
    t.assert_true(webgl::webgl_resize(ctx, 128, 96) == webgl::WebGlError.Ok, "resize 128x96 ok");
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    var fb_big: u8[128 * 96 * 4] = [0; 128 * 96 * 4];
    t.assert_true(
        webgl::webgl_read_pixels_rgba(ctx, 0, 0, 128, 96, fb_big[..]),
        "readback 128x96 after resize",
    );
    assert_pixel_rgba(t, fb_big[..], 128, 10, 10, 51, 204, 102, 255, "resized (10,10) matches UBO");
    assert_pixel_rgba(t, fb_big[..], 128, 64, 48, 51, 204, 102, 255, "resized (64,48) matches UBO");
    assert_pixel_rgba(t, fb_big[..], 128, 120, 90, 51, 204, 102, 255, "resized (120,90) matches UBO");

    webgl::delete_sync(ctx, sync);
    webgl::delete_query(ctx, q);
    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after UBO/query/sync/resize");
    webgl::webgl_destroy_context(ctx);
}

fn test_webgl2_tfb_default_fbo_and_blend(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }
    if ctx.active_backend != webgl::WebGlActiveBackend.AngleGles3 {
        webgl::webgl_destroy_context(ctx);
        return;
    }

    // 1. Default FBO WebGL2 translation: GL_BACK -> GL_COLOR_ATTACHMENT0 on ANGLE offscreen FBO.
    var back_buf: u32[1] = [webgl::GL_BACK];
    webgl::draw_buffers(ctx, back_buf[..]);
    webgl::read_buffer(ctx, webgl::GL_BACK);
    var clear_c: f32[4] = [0.0, 0.0, 1.0, 1.0];
    webgl::clear_bufferfv(ctx, webgl::GL_COLOR, 0, clear_c[..]);
    let att_type = webgl::get_framebuffer_attachment_parameter(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_BACK,
        webgl::GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE,
    );
    t.assert_true(att_type != webgl::GL_NONE as! i32, "default FBO GL_BACK attachment exists");

    var inval_atts: u32[1] = [webgl::GL_COLOR];
    webgl::invalidate_framebuffer(ctx, webgl::GL_FRAMEBUFFER, inval_atts[..]);
    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "default FBO WebGL2 ops error-free");

    // 2. Scissor + Alpha blending on live GPU.
    webgl::clear_color(ctx, 0.0, 0.0, 1.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
    webgl::scissor(ctx, 16, 16, 32, 32);
    webgl::enable(ctx, webgl::GL_BLEND);
    webgl::blend_func(ctx, webgl::GL_SRC_ALPHA, webgl::GL_ONE_MINUS_SRC_ALPHA);

    let vs_b = "#version 300 es\nlayout(location=0) in vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n";
    let fs_b = "#version 300 es\nprecision highp float;\nuniform vec4 u_c;\nout vec4 out_color;\nvoid main() { out_color = u_c; }\n";
    let prog_b = build_program(t, ctx, vs_b, fs_b);
    webgl::use_program(ctx, prog_b);
    let u_c = webgl::get_uniform_location(ctx, prog_b, "u_c");
    webgl::uniform4f(ctx, u_c, 1.0, 0.0, 0.0, 0.5);

    // Read back uniform via get_uniform_fv on live GPU.
    var uread: f32[4] = [0.0; 4];
    t.assert_true(webgl::get_uniform_fv(ctx, prog_b, u_c, uread[..]), "get_uniform_fv ok");
    t.assert_true(uread[0] > 0.99 && uread[3] > 0.49 && uread[3] < 0.51, "uniform fv matches");

    let vao_b = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao_b);
    let _ = make_fullscreen_quad_vbo(ctx);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
    webgl::disable(ctx, webgl::GL_SCISSOR_TEST);
    webgl::disable(ctx, webgl::GL_BLEND);

    var fb: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 64, 64, fb[..]), "readback blended");
    // Inside scissor: 0.5 * (255,0,0) + 0.5 * (0,0,255) = (128, 0, 128), alpha = 0.5*0.5 + 1.0*0.5 = 0.75 (191).
    assert_pixel_rgba(t, fb[..], 64, 32, 32, 128, 0, 128, 191, "blended inside scissor");
    assert_pixel_rgba(t, fb[..], 64, 4, 4, 0, 0, 255, 255, "outside scissor untouched blue");

    // 3. Transform Feedback on live ANGLE GPU: v_out = a_in * 2.0 + 1.0.
    let vs_tf = "#version 300 es\nlayout(location=0) in float a_in;\nout float v_out;\nvoid main() { v_out = a_in * 2.0 + 1.0; gl_Position = vec4(0.0); }\n";
    let fs_tf = "#version 300 es\nprecision highp float;\nout vec4 out_color;\nvoid main() { out_color = vec4(1.0); }\n";
    let vs_h = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs_h = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs_h, vs_tf);
    webgl::shader_source(ctx, fs_h, fs_tf);
    t.assert_true(webgl::compile_shader(ctx, vs_h), "TF VS compiles");
    t.assert_true(webgl::compile_shader(ctx, fs_h), "TF FS compiles");
    let prog_tf = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog_tf, vs_h);
    webgl::attach_shader(ctx, prog_tf, fs_h);
    var varyings: const u8[:][1] = ["v_out"];
    webgl::transform_feedback_varyings(ctx, prog_tf, varyings[..], webgl::GL_INTERLEAVED_ATTRIBS);
    t.assert_true(webgl::link_program(ctx, prog_tf), "TF program links");

    let vao_tf = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao_tf);
    var in_vals:  f32[4]  = [1.0, 2.5, -3.0, 10.0];
    var in_bytes: u8[>..] = [];
    pack_f32s(in_vals[..], in_bytes);
    let in_vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, in_vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, in_bytes[..], webgl::GL_STATIC_DRAW);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 1, webgl::GL_FLOAT, false, 4, 0);

    let tf_out = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, tf_out);
    webgl::buffer_data_alloc(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 16, webgl::GL_DYNAMIC_READ);
    webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0);

    let tfb = webgl::create_transform_feedback(ctx);
    webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tfb);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, tf_out);

    webgl::use_program(ctx, prog_tf);
    webgl::enable(ctx, webgl::GL_RASTERIZER_DISCARD);
    webgl::begin_transform_feedback(ctx, webgl::GL_POINTS);
    webgl::draw_arrays(ctx, webgl::GL_POINTS, 0, 4);
    webgl::end_transform_feedback(ctx);
    webgl::disable(ctx, webgl::GL_RASTERIZER_DISCARD);
    webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, 0);

    var out_raw: u8[16] = [0; 16];
    webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, tf_out);
    t.assert_true(
        webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 0, out_raw[..]),
        "TF buffer readback ok",
    );
    let f0, ok0 = binary::read_f32le(out_raw[..], 0);
    let f1, ok1 = binary::read_f32le(out_raw[..], 4);
    let f2, ok2 = binary::read_f32le(out_raw[..], 8);
    let f3, ok3 = binary::read_f32le(out_raw[..], 12);
    t.assert_true(ok0 && ok1 && ok2 && ok3, "TF floats decoded");
    t.assert_true(f0 > 2.99 && f0 < 3.01, "TF[0] == 3.0");
    t.assert_true(f1 > 5.99 && f1 < 6.01, "TF[1] == 6.0");
    t.assert_true(f2 > -5.01 && f2 < -4.99, "TF[2] == -5.0");
    t.assert_true(f3 > 20.99 && f3 < 21.01, "TF[3] == 21.0");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after TFB/blend/default-FBO");
    webgl::webgl_destroy_context(ctx);
}

fn test_webgl2_storage_msaa_depth_pbo_ubo_introspect(t: lit::T&) {
    var ctx = webgl::WebGlContext { .. };
    if !open_live_angle(t, ctx, 64, 64) { return; }
    if ctx.active_backend != webgl::WebGlActiveBackend.AngleGles3 {
        webgl::webgl_destroy_context(ctx);
        return;
    }

    // 1. Immutable tex_storage_3d (GL_TEXTURE_2D_ARRAY) sampled in ES 3.00 shader.
    let vs_arr = "#version 300 es\nlayout(location=0) in vec2 a_pos;\nvoid main() { gl_Position = vec4(a_pos, 0.0, 1.0); }\n";
    let fs_arr = "#version 300 es\nprecision highp float;\nprecision highp sampler2DArray;\nuniform sampler2DArray u_arr;\nlayout(std140) uniform LayerBlock { float u_layer; vec4 u_scale; };\nout vec4 out_color;\nvoid main() { out_color = texture(u_arr, vec3(0.5, 0.5, u_layer)) * u_scale; }\n";
    let prog = build_program(t, ctx, vs_arr, fs_arr);
    webgl::use_program(ctx, prog);

    // UBO introspection on live ANGLE GPU.
    let blk = webgl::get_uniform_block_index(ctx, prog, "LayerBlock");
    t.assert_true(blk != webgl::GL_INVALID_INDEX, "LayerBlock index found");
    var blk_name: u8[>..] = [];
    t.assert_true(
        webgl::get_active_uniform_block_name(ctx, prog, blk, blk_name),
        "get_active_uniform_block_name ok",
    );
    t.assert_true(bytes_equal(blk_name[..], "LayerBlock"), "block name == LayerBlock");
    let data_sz = webgl::get_active_uniform_block_parameter(
        ctx,
        prog,
        blk,
        webgl::GL_UNIFORM_BLOCK_DATA_SIZE,
    );
    t.assert_true(data_sz >= 32, "LayerBlock data size >= 32");

    var unames: const u8[:][2] = ["u_layer", "u_scale"];
    var uidxs:  u32[2]         = [webgl::GL_INVALID_INDEX, webgl::GL_INVALID_INDEX];
    t.assert_true(webgl::get_uniform_indices(ctx, prog, unames[..], uidxs[..]), "get_uniform_indices ok");
    t.assert_true(uidxs[0] != webgl::GL_INVALID_INDEX && uidxs[1] != webgl::GL_INVALID_INDEX, "both UBO members found");
    var offsets: i32[2] = [-1, -1];
    t.assert_true(
        webgl::get_active_uniforms(ctx, prog, uidxs[..], webgl::GL_UNIFORM_OFFSET, offsets[..]),
        "get_active_uniforms offsets ok",
    );
    t.assert_eq(offsets[0], 0, "std140 u_layer offset == 0");
    t.assert_eq(offsets[1], 16, "std140 u_scale offset == 16");

    // Upload 2-layer 1x1 RGBA8 array texture: layer 0 = red, layer 1 = white.
    let tex_arr = webgl::create_texture(ctx);
    webgl::active_texture(ctx, webgl::GL_TEXTURE0);
    webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D_ARRAY, tex_arr);
    webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_2D_ARRAY, 1, webgl::GL_RGBA8, 1, 1, 2);
    var layer0: u8[4] = [255, 0, 0, 255];
    var layer1: u8[4] = [255, 255, 255, 255];
    webgl::tex_sub_image_3d(
        ctx,
        webgl::GL_TEXTURE_2D_ARRAY,
        0,
        0,
        0,
        0,
        1,
        1,
        1,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        layer0[..],
    );
    webgl::tex_sub_image_3d(
        ctx,
        webgl::GL_TEXTURE_2D_ARRAY,
        0,
        0,
        0,
        1,
        1,
        1,
        1,
        webgl::GL_RGBA,
        webgl::GL_UNSIGNED_BYTE,
        layer1[..],
    );
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D_ARRAY, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_NEAREST as! i32);
    webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D_ARRAY, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
    webgl::uniform1i(ctx, webgl::get_uniform_location(ctx, prog, "u_arr"), 0);

    // Select layer 1 (white) * scale (0.0, 0.5, 1.0, 1.0) -> (0, 128, 255, 255).
    webgl::uniform_block_binding(ctx, prog, blk, 1);
    var ubo_f: f32[8]  = [1.0, 0.0, 0.0, 0.0, 0.0, 0.5, 1.0, 1.0];
    var ubo_b: u8[>..] = [];
    pack_f32s(ubo_f[..], ubo_b);
    let ubo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_UNIFORM_BUFFER, ubo);
    webgl::buffer_data(ctx, webgl::GL_UNIFORM_BUFFER, ubo_b[..], webgl::GL_STATIC_DRAW);
    webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 1, ubo);

    // 2. Render into a 4x MSAA RBO FBO, resolve via blit_framebuffer, then read back via PBO!
    let msaa_rbo = webgl::create_renderbuffer(ctx);
    webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, msaa_rbo);
    webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 64, 64);
    let msaa_fbo = webgl::create_framebuffer(ctx);
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, msaa_fbo);
    webgl::framebuffer_renderbuffer(
        ctx,
        webgl::GL_FRAMEBUFFER,
        webgl::GL_COLOR_ATTACHMENT0,
        webgl::GL_RENDERBUFFER,
        msaa_rbo,
    );
    t.assert_eq(
        webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
        webgl::GL_FRAMEBUFFER_COMPLETE,
        "4x MSAA FBO complete",
    );

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);
    let _ = make_fullscreen_quad_vbo(ctx);
    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    // Resolve MSAA FBO -> default FBO (0).
    webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, msaa_fbo);
    webgl::bind_framebuffer(ctx, webgl::GL_DRAW_FRAMEBUFFER, 0);
    webgl::blit_framebuffer(
        ctx,
        0,
        0,
        64,
        64,
        0,
        0,
        64,
        64,
        webgl::GL_COLOR_BUFFER_BIT,
        webgl::GL_NEAREST,
    );

    // Read resolved pixel via PIXEL_PACK_BUFFER (read_pixels_pbo + get_buffer_sub_data).
    webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
    let pbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, pbo);
    webgl::buffer_data_alloc(ctx, webgl::GL_PIXEL_PACK_BUFFER, 16, webgl::GL_STREAM_READ);
    webgl::read_pixels_pbo(ctx, 32, 32, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 0);
    var pbo_px: u8[16] = [0; 16];
    t.assert_true(
        webgl::get_buffer_sub_data(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0, pbo_px[..]),
        "PBO readback ok",
    );
    assert_pixel_rgba(t, pbo_px[..], 2, 0, 0, 0, 128, 255, 255, "MSAA + 2DArray + PBO pixel matches");
    webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0);

    // 3. Depth test ordering: draw far green quad (z=0.5), then closer red quad (z=-0.5), then farther blue quad (z=0.8).
    let vs_z = "#version 300 es\nlayout(location=0) in vec2 a_pos;\nuniform float u_z;\nvoid main() { gl_Position = vec4(a_pos, u_z, 1.0); }\n";
    let fs_z = "#version 300 es\nprecision highp float;\nuniform vec4 u_col;\nout vec4 out_color;\nvoid main() { out_color = u_col; }\n";
    let prog_z = build_program(t, ctx, vs_z, fs_z);
    webgl::use_program(ctx, prog_z);
    let uz = webgl::get_uniform_location(ctx, prog_z, "u_z");
    let uc = webgl::get_uniform_location(ctx, prog_z, "u_col");

    webgl::enable(ctx, webgl::GL_DEPTH_TEST);
    webgl::depth_func(ctx, webgl::GL_LESS);
    webgl::clear_depth(ctx, 1.0);
    webgl::clear_color(ctx, 0.0, 0.0, 0.0, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT | webgl::GL_DEPTH_BUFFER_BIT);

    webgl::uniform1f(ctx, uz, 0.5);
    webgl::uniform4f(ctx, uc, 0.0, 1.0, 0.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    webgl::uniform1f(ctx, uz, -0.5);
    webgl::uniform4f(ctx, uc, 1.0, 0.0, 0.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    webgl::uniform1f(ctx, uz, 0.8);
    webgl::uniform4f(ctx, uc, 0.0, 0.0, 1.0, 1.0);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);

    var zpx: u8[16] = [0; 16];
    t.assert_true(webgl::webgl_read_pixels_rgba(ctx, 32, 32, 2, 2, zpx[..]), "readback depth test");
    assert_pixel_rgba(t, zpx[..], 2, 0, 0, 255, 0, 0, 255, "closest z=-0.5 red won depth test");

    t.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no GL error after storage/MSAA/PBO/depth");
    webgl::webgl_destroy_context(ctx);
}

fn main() {
    var runner = lit::new_runner("Live ANGLE GPU Integration Suite", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. GPU Info, Extensions & Shader Reflection", test_gpu_info_and_shaders);
    lit::run_case(runner, "2. VBO/EBO/VAO & Uniform Rasterization", test_quad_triangle_rasterization);
    lit::run_case(runner, "3. 2D Texture & Sampler Object Sampling", test_texture_2d_and_sampler);
    lit::run_case(runner, "4. Offscreen FBO, MRT & Blit Framebuffer", test_offscreen_fbo_mrt_and_blit);
    lit::run_case(runner, "5. WebGL 2.0 Instancing & Buffer Copy/Readback", test_webgl2_instancing_and_buffers);
    lit::run_case(runner, "6. WebGL 2.0 UBO, Query, Sync & Resize", test_webgl2_ubo_query_sync_and_resize);
    lit::run_case(runner, "7. WebGL 2.0 TFB, Default-FBO Ops & Blending", test_webgl2_tfb_default_fbo_and_blend);
    lit::run_case(
        runner,
        "8. WebGL 2.0 2DArray, MSAA Resolve, PBO Readback & Depth",
        test_webgl2_storage_msaa_depth_pbo_ubo_introspect,
    );
    let ok = lit::finish(runner);
    assert(ok);
}
