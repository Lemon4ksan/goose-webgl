// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Standalone offscreen WebGL 2.0 triangle example.
// Uses ANGLE (`vendor/angle`) when present and falls back to `SoftwareNull`.
import binary;
import std;
import webgl from "..";

fn pack_vertices(verts: const f32[:], out: u8[>..]&) {
    for v in verts {
        binary::write_f32le(out, v);
    }
}

fn compile_program(ctx: webgl::WebGlContext&) -> u32 {
    let vs_src = "#version 300 es\nlayout(location = 0) in vec2 a_pos;\nvoid main() {\n    gl_Position = vec4(a_pos, 0.0, 1.0);\n}\n";
    let fs_src = "#version 300 es\nprecision highp float;\nout vec4 out_color;\nvoid main() {\n    out_color = vec4(0.95, 0.35, 0.15, 1.0);\n}\n";

    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, vs_src);
    webgl::shader_source(ctx, fs, fs_src);
    assert(webgl::compile_shader(ctx, vs));
    assert(webgl::compile_shader(ctx, fs));

    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    assert(webgl::link_program(ctx, prog));
    webgl::delete_shader(ctx, vs);
    webgl::delete_shader(ctx, fs);
    return prog;
}

fn main() {
    let width:  u32 = 64;
    let height: u32 = 64;

    var ctx = webgl::WebGlContext { .. };
    let err = webgl::webgl_create_context(
        ctx,
        width,
        height,
        webgl::WebGlBackend.AutoAngle,
        webgl::WebGlLimits { .. },
        "vendor/angle",
    );
    assert(err == webgl::WebGlError.Ok);
    defer webgl::webgl_destroy_context(ctx);

    let prog = compile_program(ctx);
    webgl::use_program(ctx, prog);

    let vao = webgl::create_vertex_array(ctx);
    webgl::bind_vertex_array(ctx, vao);

    var verts:  f32[6]  = [0.0, 0.75, -0.75, -0.75, 0.75, -0.75];
    var vbytes: u8[>..] = [];
    pack_vertices(verts[..], vbytes);

    let vbo = webgl::create_buffer(ctx);
    webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
    webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, vbytes[..], webgl::GL_STATIC_DRAW);

    webgl::enable_vertex_attrib_array(ctx, 0);
    webgl::vertex_attrib_pointer(ctx, 0, 2, webgl::GL_FLOAT, false, 8, 0);

    webgl::viewport(ctx, 0, 0, width as! i32, height as! i32);
    webgl::clear_color(ctx, 0.08, 0.12, 0.20, 1.0);
    webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
    webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
    assert(webgl::get_error(ctx) == webgl::GL_NO_ERROR);

    var pixels: u8[64 * 64 * 4] = [0; 64 * 64 * 4];
    assert(webgl::webgl_read_pixels_rgba(ctx, 0, 0, width as! i32, height as! i32, pixels[..]));

    let center = (((height / 2) * width + (width / 2)) * 4) as i64;
    print("backend=", webgl::webgl_active_backend_name(ctx.active_backend));
    print(
        "center_rgba=(",
        pixels[center + 0],
        ",",
        pixels[center + 1],
        ",",
        pixels[center + 2],
        ",",
        pixels[center + 3],
        ")",
    );

    webgl::delete_buffer(ctx, vbo);
    webgl::delete_vertex_array(ctx, vao);
    webgl::delete_program(ctx, prog);
}
