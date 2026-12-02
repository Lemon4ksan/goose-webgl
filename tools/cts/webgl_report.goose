// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Standalone webglreport.com-style WebGL 1.0 / 2.0 capability and limits reporter.
//
// Usage:
//   goose build -o bin/webgl_report.exe tools/cts/webgl_report.goose
//   ./bin/webgl_report.exe [angle_lib_dir] [--software]
import os;
import std;
import webgl from "../..";

fn print_kv_str(label: const u8[:], value: const u8[:]) {
    var line: u8[>..] = [];
    line.append("  ");
    line.append(label);
    while line.len < 48 {
        line.push(' ');
    }
    line.append(value);
    line.push('\n');
    write_stdout(line[..]);
}

fn print_kv_i64(label: const u8[:], value: i64) {
    var buf: u8[>..] = [];
    format_int(buf, value, 10, 0, ' ');
    print_kv_str(label, buf[..]);
}

fn print_kv_f32(label: const u8[:], value: f32) {
    var buf: u8[>..] = [];
    format_flt(buf, value, 4);
    print_kv_str(label, buf[..]);
}

fn print_kv_bool(label: const u8[:], value: bool) {
    print_kv_str(label, if value { "true" } else { "false" });
}

fn print_kv_i32_pair(label: const u8[:], a: i32, b: i32) {
    var buf: u8[>..] = [];
    buf.push('[');
    format_int(buf, a, 10, 0, ' ');
    buf.append(", ");
    format_int(buf, b, 10, 0, ' ');
    buf.push(']');
    print_kv_str(label, buf[..]);
}

fn print_kv_f32_pair(label: const u8[:], a: f32, b: f32) {
    var buf: u8[>..] = [];
    buf.push('[');
    format_flt(buf, a, 2);
    buf.append(", ");
    format_flt(buf, b, 2);
    buf.push(']');
    print_kv_str(label, buf[..]);
}

fn print_section(title: const u8[:]) {
    var line: u8[>..] = [];
    line.push('\n');
    line.append("=== ");
    line.append(title);
    line.append(" ===\n");
    write_stdout(line[..]);
}

fn print_param_str(ctx: webgl::WebGlContext&, label: const u8[:], pname: u32) {
    var val: u8[>..] = [];
    if webgl::get_parameter_str(ctx, pname, val) {
        print_kv_str(label, val[..]);
    } else {
        print_kv_str(label, "<unavailable>");
    }
}

fn print_param_i32(ctx: webgl::WebGlContext&, label: const u8[:], pname: u32) {
    let v = webgl::get_parameter_i32(ctx, pname);
    print_kv_i64(label, v);
}

fn print_param_i64(ctx: webgl::WebGlContext&, label: const u8[:], pname: u32) {
    let v = webgl::get_parameter_i64(ctx, pname);
    print_kv_i64(label, v);
}

fn print_precision(
    ctx:            webgl::WebGlContext&,
    label:          const u8[:],
    shader_type:    u32,
    precision_type: u32,
) {
    var rmin: i32 = 0;
    var rmax: i32 = 0;
    var prec: i32 = 0;
    let ok = webgl::get_shader_precision_format(ctx, shader_type, precision_type, rmin, rmax, prec);
    if !ok {
        print_kv_str(label, "<unavailable>");
        return;
    }
    var buf: u8[>..] = [];
    buf.append("range=[-2^");
    format_int(buf, rmin, 10, 0, ' ');
    buf.append(", 2^");
    format_int(buf, rmax, 10, 0, ' ');
    buf.append("], precision=");
    format_int(buf, prec, 10, 0, ' ');
    print_kv_str(label, buf[..]);
}

fn print_extensions(ctx: webgl::WebGlContext&) {
    var ext_buf: u8[>..] = [];
    let ok = webgl::get_supported_extensions(ctx, ext_buf);
    if !ok {
        print_kv_str("Supported Extensions", "<unavailable>");
        return;
    }
    let parts = split(ext_buf[..], ' ');
    var count: i64 = 0;
    for i in parts.len {
        if parts[i].len > 0 {
            count += 1;
        }
    }
    print_kv_i64("Extension Count", count);
    for i in parts.len {
        let p = parts[i];
        if p.len > 0 {
            var line: u8[>..] = [];
            line.append("  - ");
            line.append(p);
            line.push('\n');
            write_stdout(line[..]);
        }
    }
}

fn print_identity_and_attrs(ctx: webgl::WebGlContext&, lib_dir: const u8[:]) {
    print_section("Context & Driver");
    print_kv_str("ANGLE Lib Dir", lib_dir);
    print_kv_str("Active Backend", webgl::webgl_active_backend_name(ctx.active_backend));
    print_param_str(ctx, "GL_VENDOR", webgl::GL_VENDOR);
    print_param_str(ctx, "GL_RENDERER", webgl::GL_RENDERER);
    print_param_str(ctx, "GL_VERSION", webgl::GL_VERSION);
    print_param_str(ctx, "GL_SHADING_LANGUAGE_VERSION", webgl::GL_SHADING_LANGUAGE_VERSION);

    if webgl::get_extension(ctx, "WEBGL_debug_renderer_info") {
        print_param_str(ctx, "UNMASKED_VENDOR_WEBGL", webgl::GL_UNMASKED_VENDOR_WEBGL);
        print_param_str(ctx, "UNMASKED_RENDERER_WEBGL", webgl::GL_UNMASKED_RENDERER_WEBGL);
    } else {
        print_kv_str("WEBGL_debug_renderer_info", "<not supported>");
    }

    print_section("Context Attributes");
    let attrs = webgl::get_context_attributes(ctx);
    print_kv_bool("alpha", attrs.alpha);
    print_kv_bool("depth", attrs.depth);
    print_kv_bool("stencil", attrs.stencil);
    print_kv_bool("antialias", attrs.antialias);
    print_kv_bool("premultipliedAlpha", attrs.premultiplied_alpha);
    print_kv_bool("preserveDrawingBuffer", attrs.preserve_drawing_buffer);
    print_kv_bool("failIfMajorPerformanceCaveat", attrs.fail_if_major_performance_caveat);
    print_kv_bool("desynchronized", attrs.desynchronized);
}

fn print_framebuffer_and_rasterizer(ctx: webgl::WebGlContext&) {
    print_section("Framebuffer & Rasterizer");
    print_param_i32(ctx, "RED_BITS", webgl::GL_RED_BITS);
    print_param_i32(ctx, "GREEN_BITS", webgl::GL_GREEN_BITS);
    print_param_i32(ctx, "BLUE_BITS", webgl::GL_BLUE_BITS);
    print_param_i32(ctx, "ALPHA_BITS", webgl::GL_ALPHA_BITS);
    print_param_i32(ctx, "DEPTH_BITS", webgl::GL_DEPTH_BITS);
    print_param_i32(ctx, "STENCIL_BITS", webgl::GL_STENCIL_BITS);
    print_param_i32(ctx, "SUBPIXEL_BITS", webgl::GL_SUBPIXEL_BITS);
    print_param_i32(ctx, "SAMPLE_BUFFERS", webgl::GL_SAMPLE_BUFFERS);
    print_param_i32(ctx, "SAMPLES", webgl::GL_SAMPLES);
    print_param_i32(ctx, "MAX_SAMPLES", webgl::GL_MAX_SAMPLES);
    print_param_i32(ctx, "MAX_RENDERBUFFER_SIZE", webgl::GL_MAX_RENDERBUFFER_SIZE);
    print_param_i32(ctx, "MAX_COLOR_ATTACHMENTS", webgl::GL_MAX_COLOR_ATTACHMENTS);
    print_param_i32(ctx, "MAX_DRAW_BUFFERS", webgl::GL_MAX_DRAW_BUFFERS);

    var vp: i32[2] = [0; 2];
    if webgl::get_parameter_iv(ctx, webgl::GL_MAX_VIEWPORT_DIMS, vp[..]) == 2 {
        print_kv_i32_pair("MAX_VIEWPORT_DIMS", vp[0], vp[1]);
    }
    var pt: f32[2] = [0.0; 2];
    if webgl::get_parameter_fv(ctx, webgl::GL_ALIASED_POINT_SIZE_RANGE, pt[..]) == 2 {
        print_kv_f32_pair("ALIASED_POINT_SIZE_RANGE", pt[0], pt[1]);
    }
    var lw: f32[2] = [0.0; 2];
    if webgl::get_parameter_fv(ctx, webgl::GL_ALIASED_LINE_WIDTH_RANGE, lw[..]) == 2 {
        print_kv_f32_pair("ALIASED_LINE_WIDTH_RANGE", lw[0], lw[1]);
    }
    print_param_i32(ctx, "IMPLEMENTATION_COLOR_READ_FORMAT", webgl::GL_IMPLEMENTATION_COLOR_READ_FORMAT);
    print_param_i32(ctx, "IMPLEMENTATION_COLOR_READ_TYPE", webgl::GL_IMPLEMENTATION_COLOR_READ_TYPE);
}

fn print_textures_and_shaders(ctx: webgl::WebGlContext&) {
    print_section("Textures");
    print_param_i32(ctx, "MAX_TEXTURE_SIZE", webgl::GL_MAX_TEXTURE_SIZE);
    print_param_i32(ctx, "MAX_CUBE_MAP_TEXTURE_SIZE", webgl::GL_MAX_CUBE_MAP_TEXTURE_SIZE);
    print_param_i32(ctx, "MAX_3D_TEXTURE_SIZE", webgl::GL_MAX_3D_TEXTURE_SIZE);
    print_param_i32(ctx, "MAX_ARRAY_TEXTURE_LAYERS", webgl::GL_MAX_ARRAY_TEXTURE_LAYERS);
    print_param_i32(ctx, "MAX_TEXTURE_IMAGE_UNITS", webgl::GL_MAX_TEXTURE_IMAGE_UNITS);
    print_param_i32(ctx, "MAX_VERTEX_TEXTURE_IMAGE_UNITS", webgl::GL_MAX_VERTEX_TEXTURE_IMAGE_UNITS);
    print_param_i32(ctx, "MAX_COMBINED_TEXTURE_IMAGE_UNITS", webgl::GL_MAX_COMBINED_TEXTURE_IMAGE_UNITS);
    print_kv_f32("MAX_TEXTURE_LOD_BIAS", webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_LOD_BIAS));
    if webgl::get_extension(ctx, "EXT_texture_filter_anisotropic") {
        let aniso = webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT);
        print_kv_f32("MAX_TEXTURE_MAX_ANISOTROPY_EXT", aniso);
    } else {
        print_kv_str("MAX_TEXTURE_MAX_ANISOTROPY_EXT", "<not supported>");
    }
    print_param_i32(ctx, "MIN_PROGRAM_TEXEL_OFFSET", webgl::GL_MIN_PROGRAM_TEXEL_OFFSET);
    print_param_i32(ctx, "MAX_PROGRAM_TEXEL_OFFSET", webgl::GL_MAX_PROGRAM_TEXEL_OFFSET);

    print_section("Vertex, Uniform, UBO & Transform Feedback Limits");
    print_param_i32(ctx, "MAX_VERTEX_ATTRIBS", webgl::GL_MAX_VERTEX_ATTRIBS);
    print_param_i32(ctx, "MAX_VERTEX_UNIFORM_VECTORS", webgl::GL_MAX_VERTEX_UNIFORM_VECTORS);
    print_param_i32(ctx, "MAX_FRAGMENT_UNIFORM_VECTORS", webgl::GL_MAX_FRAGMENT_UNIFORM_VECTORS);
    print_param_i32(ctx, "MAX_VARYING_VECTORS", webgl::GL_MAX_VARYING_VECTORS);
    print_param_i32(ctx, "MAX_VERTEX_UNIFORM_COMPONENTS", webgl::GL_MAX_VERTEX_UNIFORM_COMPONENTS);
    print_param_i32(ctx, "MAX_FRAGMENT_UNIFORM_COMPONENTS", webgl::GL_MAX_FRAGMENT_UNIFORM_COMPONENTS);
    print_param_i32(ctx, "MAX_VARYING_COMPONENTS", webgl::GL_MAX_VARYING_COMPONENTS);
    print_param_i32(ctx, "MAX_VERTEX_OUTPUT_COMPONENTS", webgl::GL_MAX_VERTEX_OUTPUT_COMPONENTS);
    print_param_i32(ctx, "MAX_FRAGMENT_INPUT_COMPONENTS", webgl::GL_MAX_FRAGMENT_INPUT_COMPONENTS);
    print_param_i32(ctx, "MAX_VERTEX_UNIFORM_BLOCKS", webgl::GL_MAX_VERTEX_UNIFORM_BLOCKS);
    print_param_i32(ctx, "MAX_FRAGMENT_UNIFORM_BLOCKS", webgl::GL_MAX_FRAGMENT_UNIFORM_BLOCKS);
    print_param_i32(ctx, "MAX_COMBINED_UNIFORM_BLOCKS", webgl::GL_MAX_COMBINED_UNIFORM_BLOCKS);
    print_param_i32(ctx, "MAX_UNIFORM_BUFFER_BINDINGS", webgl::GL_MAX_UNIFORM_BUFFER_BINDINGS);
    print_param_i64(ctx, "MAX_UNIFORM_BLOCK_SIZE", webgl::GL_MAX_UNIFORM_BLOCK_SIZE);
    print_param_i32(ctx, "UNIFORM_BUFFER_OFFSET_ALIGNMENT", webgl::GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT);
    print_param_i64(
        ctx,
        "MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS",
        webgl::GL_MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS,
    );
    print_param_i64(
        ctx,
        "MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS",
        webgl::GL_MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS,
    );
    print_param_i32(ctx, "MAX_ELEMENTS_VERTICES", webgl::GL_MAX_ELEMENTS_VERTICES);
    print_param_i32(ctx, "MAX_ELEMENTS_INDICES", webgl::GL_MAX_ELEMENTS_INDICES);
    print_param_i64(ctx, "MAX_ELEMENT_INDEX", webgl::GL_MAX_ELEMENT_INDEX);
    print_param_i32(
        ctx,
        "MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS",
        webgl::GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS,
    );
    print_param_i32(
        ctx,
        "MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS",
        webgl::GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS,
    );
    print_param_i32(
        ctx,
        "MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS",
        webgl::GL_MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS,
    );
    print_param_i64(ctx, "MAX_SERVER_WAIT_TIMEOUT", webgl::GL_MAX_SERVER_WAIT_TIMEOUT);
    print_param_i64(ctx, "MAX_CLIENT_WAIT_TIMEOUT_WEBGL", webgl::GL_MAX_CLIENT_WAIT_TIMEOUT_WEBGL);

    print_section("Shader Precision Formats");
    print_precision(ctx, "VERTEX   LOW_FLOAT", webgl::GL_VERTEX_SHADER, webgl::GL_LOW_FLOAT);
    print_precision(ctx, "VERTEX   MEDIUM_FLOAT", webgl::GL_VERTEX_SHADER, webgl::GL_MEDIUM_FLOAT);
    print_precision(ctx, "VERTEX   HIGH_FLOAT", webgl::GL_VERTEX_SHADER, webgl::GL_HIGH_FLOAT);
    print_precision(ctx, "VERTEX   LOW_INT", webgl::GL_VERTEX_SHADER, webgl::GL_LOW_INT);
    print_precision(ctx, "VERTEX   MEDIUM_INT", webgl::GL_VERTEX_SHADER, webgl::GL_MEDIUM_INT);
    print_precision(ctx, "VERTEX   HIGH_INT", webgl::GL_VERTEX_SHADER, webgl::GL_HIGH_INT);
    print_precision(ctx, "FRAGMENT LOW_FLOAT", webgl::GL_FRAGMENT_SHADER, webgl::GL_LOW_FLOAT);
    print_precision(ctx, "FRAGMENT MEDIUM_FLOAT", webgl::GL_FRAGMENT_SHADER, webgl::GL_MEDIUM_FLOAT);
    print_precision(ctx, "FRAGMENT HIGH_FLOAT", webgl::GL_FRAGMENT_SHADER, webgl::GL_HIGH_FLOAT);
    print_precision(ctx, "FRAGMENT LOW_INT", webgl::GL_FRAGMENT_SHADER, webgl::GL_LOW_INT);
    print_precision(ctx, "FRAGMENT MEDIUM_INT", webgl::GL_FRAGMENT_SHADER, webgl::GL_MEDIUM_INT);
    print_precision(ctx, "FRAGMENT HIGH_INT", webgl::GL_FRAGMENT_SHADER, webgl::GL_HIGH_INT);
}

fn main() {
    let argv = args();
    var lib_dir: u8[>..] = [];
    var use_software = false;

    for i in 1..argv.len {
        let a = argv[i];
        if a == "--software" {
            use_software = true;
        } else {
            if lib_dir.len > 0 { lib_dir.clear(); }
            lib_dir.append(a);
        }
    }
    if lib_dir.len == 0 {
        lib_dir.append("vendor/angle");
    }

    var ctx = webgl::WebGlContext { .. };
    let backend = if use_software {
        webgl::WebGlBackend.SoftwareNull
    } else {
        webgl::WebGlBackend.AutoAngle
    };
    let err = webgl::webgl_create_context(
        ctx,
        256,
        256,
        backend,
        webgl::WebGlLimits { .. },
        lib_dir[..],
    );
    if err != webgl::WebGlError.Ok {
        write_stderr("ERROR: failed to create WebGL context: ");
        write_stderr(webgl::webgl_error_name(err));
        write_stderr("\n");
        abort("webgl_create_context failed");
    }

    write_stdout("goose-webgl Capability Report (webglreport-style)\n");
    print_identity_and_attrs(ctx, lib_dir[..]);
    print_framebuffer_and_rasterizer(ctx);
    print_textures_and_shaders(ctx);

    print_section("Supported Extensions");
    print_extensions(ctx);

    let gl_err = webgl::get_error(ctx);
    print_section("Diagnostics");
    print_kv_i64("Final gl.getError()", gl_err);

    webgl::webgl_destroy_context(ctx);
    flush_stdout();
}
