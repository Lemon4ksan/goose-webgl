// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Verification suite for WebGL 2.0 features (gl/webgl2.goose + shim/bridge_webgl2.c):
// buffer copy/readback, indexed UBO/TFB bindings, UBO & frag-data reflection,
// instancing divisor, integer vertex attributes, drawRangeElements, queries,
// fence sync objects, and transform feedback.
//
// RUN: goose build -o %t.exe %s
// RUN: %t.exe
import std;
import webgl from "..";
import lit from "github.com/Lemon4ksan/goose-lit@v0.1.0";

fn make_linked_webgl2_program(
    ctx:    webgl::WebGlContext&,
    vs_src: const u8[:],
    fs_src: const u8[:],
) -> u32 {
    let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
    let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
    webgl::shader_source(ctx, vs, vs_src);
    webgl::shader_source(ctx, fs, fs_src);
    let _ = webgl::compile_shader(ctx, vs);
    let _ = webgl::compile_shader(ctx, fs);
    let prog = webgl::create_program(ctx);
    webgl::attach_shader(ctx, prog, vs);
    webgl::attach_shader(ctx, prog, fs);
    let _ = webgl::link_program(ctx, prog);
    return prog;
}

fn test_buffer_copy_and_readback(t: lit::T&) {
    t.run("copy_buffer_sub_data and get_buffer_sub_data") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let src = webgl::create_buffer(ctx);
        let dst = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, src);
        webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, dst);

        var src_data: u8[16] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
        webgl::buffer_data(ctx, webgl::GL_COPY_READ_BUFFER, src_data[..], webgl::GL_STATIC_DRAW);
        webgl::buffer_data_alloc(ctx, webgl::GL_COPY_WRITE_BUFFER, 16, webgl::GL_DYNAMIC_COPY);

        // Copy middle 8 bytes [4..12) to dst offset 2.
        webgl::copy_buffer_sub_data(
            ctx,
            webgl::GL_COPY_READ_BUFFER,
            webgl::GL_COPY_WRITE_BUFFER,
            4,
            2,
            8,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "cross-buffer copy ok");

        var out: u8[16] = [0xAA; 16];
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_WRITE_BUFFER, 0, out[..]),
            "full buffer readback ok",
        );
        sub.assert_eq(out[0], 0 as u8, "dst[0] zero-initialized");
        sub.assert_eq(out[2], 4 as u8, "dst[2] == 4");
        sub.assert_eq(out[9], 11 as u8, "dst[9] == 11");
        sub.assert_eq(out[10], 0 as u8, "dst[10] untouched");

        // Sub-range readback at non-zero offset.
        var slice4: u8[4] = [0; 4];
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_WRITE_BUFFER, 4, slice4[..]),
            "offset readback ok",
        );
        sub.assert_eq(slice4[0], 6 as u8, "slice4[0] == 6");
        sub.assert_eq(slice4[3], 9 as u8, "slice4[3] == 9");

        // Zero-length readback on bound buffer succeeds.
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_WRITE_BUFFER, 16, slice4[0..0]),
            "empty readback at end ok",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "empty readback no error");

        // Non-overlapping self-copy succeeds; overlapping self-copy rejected.
        webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, src);
        webgl::copy_buffer_sub_data(
            ctx,
            webgl::GL_COPY_READ_BUFFER,
            webgl::GL_COPY_WRITE_BUFFER,
            0,
            8,
            4,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "non-overlapping self-copy ok");
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 8, slice4[..]),
            "read self-copied range",
        );
        sub.assert_eq(slice4[0], 0 as u8, "self-copy byte 0");
        sub.assert_eq(slice4[3], 3 as u8, "self-copy byte 3");

        webgl::copy_buffer_sub_data(
            ctx,
            webgl::GL_COPY_READ_BUFFER,
            webgl::GL_COPY_WRITE_BUFFER,
            2,
            4,
            4,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "overlapping self-copy rejected");

        // Out-of-bounds copy and readback rejected.
        webgl::copy_buffer_sub_data(
            ctx,
            webgl::GL_COPY_READ_BUFFER,
            webgl::GL_COPY_WRITE_BUFFER,
            12,
            0,
            8,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob copy rejected");
        sub.assert_false(
            webgl::get_buffer_sub_data(ctx, webgl::GL_COPY_READ_BUFFER, 14, slice4[..]),
            "oob readback fails",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob readback error");

        // ELEMENT_ARRAY_BUFFER separation in copy_buffer_sub_data.
        let ebo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
        webgl::buffer_data_alloc(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 16, webgl::GL_STATIC_DRAW);
        webgl::copy_buffer_sub_data(
            ctx,
            webgl::GL_ELEMENT_ARRAY_BUFFER,
            webgl::GL_COPY_WRITE_BUFFER,
            0,
            0,
            4,
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "EBO to non-EBO copy rejected",
        );

        // Invalid enum and unbound buffer checks.
        webgl::copy_buffer_sub_data(ctx, 0xDEAD, webgl::GL_COPY_WRITE_BUFFER, 0, 0, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid copy target");
        sub.assert_false(
            webgl::get_buffer_sub_data(ctx, 0xDEAD, 0, slice4[..]),
            "invalid readback target fails",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid readback target error");
        webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0);
        sub.assert_false(
            webgl::get_buffer_sub_data(ctx, webgl::GL_PIXEL_PACK_BUFFER, 0, slice4[..]),
            "unbound target readback fails",
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "unbound readback error",
        );

        webgl::webgl_destroy_context(ctx);
    };

    t.run("Indexed Buffer Bindings (UBO & TFB) and get_indexed_parameter") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let ubo = webgl::create_buffer(ctx);
        let tfb_buf = webgl::create_buffer(ctx);
        let ebo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);

        // bind_buffer_base and bind_buffer_range on UNIFORM_BUFFER.
        webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 2, ubo);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "bind_buffer_base UBO ok");
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_UNIFORM_BUFFER_BINDING, 2),
            ubo,
            "UBO binding slot 2",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_START, 2),
            0 as i64,
            "UBO base start == 0",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter(ctx, webgl::GL_UNIFORM_BUFFER_SIZE, 2),
            0 as i64,
            "UBO base size == 0",
        );

        webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 3, ubo, 256, 128);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "bind_buffer_range UBO ok");
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_UNIFORM_BUFFER_BINDING, 3),
            ubo,
            "UBO range binding slot 3",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_START, 3),
            256 as i64,
            "UBO range start == 256",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_SIZE, 3),
            128 as i64,
            "UBO range size == 128",
        );

        // Alignment, size, index, target, and EBO separation errors.
        webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 3, ubo, 16, 64);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "unaligned UBO offset rejected");
        webgl::bind_buffer_range(ctx, webgl::GL_UNIFORM_BUFFER, 3, ubo, 0, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "zero range size rejected");
        webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 32, ubo);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "index >= 32 rejected");
        webgl::bind_buffer_base(ctx, webgl::GL_ARRAY_BUFFER, 0, ubo);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid indexed target");
        webgl::bind_buffer_base(ctx, webgl::GL_UNIFORM_BUFFER, 0, ebo);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "EBO cannot bind to UBO",
        );

        // Per-TFB indexed bindings + default TFB isolation.
        let tf1 = webgl::create_transform_feedback(ctx);
        let tf2 = webgl::create_transform_feedback(ctx);
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf1);
        webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 1, tfb_buf, 8, 64);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "TFB range binding ok");
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_BINDING, 1),
            tfb_buf,
            "tf1 slot 1 bound",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_START, 1),
            8 as i64,
            "tf1 slot 1 start",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_SIZE, 1),
            64 as i64,
            "tf1 slot 1 size",
        );

        // Unaligned TFB range rejected (must be multiple of 4).
        webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 1, tfb_buf, 2, 64);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "unaligned TFB offset rejected");
        webgl::bind_buffer_range(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 1, tfb_buf, 8, 6);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "unaligned TFB size rejected");

        // Switching to tf2 isolates bindings.
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf2);
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_BINDING, 1),
            0 as u32,
            "tf2 slot 1 independent",
        );
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf1);

        // Deleting buffers clears indexed UBO and TFB slots.
        webgl::delete_buffer(ctx, ubo);
        webgl::delete_buffer(ctx, tfb_buf);
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_UNIFORM_BUFFER_BINDING, 3),
            0 as u32,
            "deleted UBO cleared",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_i64(ctx, webgl::GL_UNIFORM_BUFFER_START, 3),
            0 as i64,
            "deleted UBO offset cleared",
        );
        sub.assert_eq(
            webgl::get_indexed_parameter_u32(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_BINDING, 1),
            0 as u32,
            "deleted TFB buffer cleared",
        );

        // Invalid get_indexed_parameter args.
        let _ = webgl::get_indexed_parameter(ctx, 0xDEAD, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid indexed pname");
        let _ = webgl::get_indexed_parameter(ctx, webgl::GL_UNIFORM_BUFFER_BINDING, 32);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "invalid indexed index");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_ubos_and_frag_data(t: lit::T&) {
    t.run("UBO Introspection, Block Binding, Active Uniforms, and FragData") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vs_src = "#version 300 es\nlayout(std140) uniform CameraBlock { mat4 u_view; vec4 u_eye; };\nuniform float u_scale;\nin vec3 a_pos;\nout vec3 v_world;\nvoid main() { v_world = a_pos * u_scale; gl_Position = u_view * vec4(v_world, 1.0) + u_eye; }";
        let fs_src = "#version 300 es\nprecision mediump float;\nlayout(std140) uniform CameraBlock { mat4 u_view; vec4 u_eye; };\nlayout(std140) uniform MaterialBlock { vec4 u_albedo; float u_roughness; } mat;\nin vec3 v_world;\nlayout(location = 0) out vec4 fragColor;\nlayout(location = 2) out vec4 fragNormal;\nvoid main() { fragColor = mat.u_albedo; fragNormal = vec4(v_world, mat.u_roughness); }";
        let prog = make_linked_webgl2_program(ctx, vs_src, fs_src);
        sub.assert_true(prog != 0, "program linked");

        // Block index queries.
        let cam_idx = webgl::get_uniform_block_index(ctx, prog, "CameraBlock");
        let mat_idx = webgl::get_uniform_block_index(ctx, prog, "MaterialBlock");
        let miss_idx = webgl::get_uniform_block_index(ctx, prog, "MissingBlock");
        sub.assert_eq(cam_idx, 0 as u32, "CameraBlock index == 0");
        sub.assert_eq(mat_idx, 1 as u32, "MaterialBlock index == 1");
        sub.assert_eq(miss_idx, webgl::GL_INVALID_INDEX, "missing block returns INVALID_INDEX");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "no error on missing block");

        // Block names.
        var bname: u8[>..] = [];
        sub.assert_true(
            webgl::get_active_uniform_block_name(ctx, prog, cam_idx, bname),
            "CameraBlock name ok",
        );
        sub.assert_eq(bname[..], "CameraBlock", "CameraBlock name matches");
        sub.assert_true(
            webgl::get_active_uniform_block_name(ctx, prog, mat_idx, bname),
            "MaterialBlock name ok",
        );
        sub.assert_eq(bname[..], "MaterialBlock", "MaterialBlock name matches");
        sub.assert_false(
            webgl::get_active_uniform_block_name(ctx, prog, 9, bname),
            "oob block name fails",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob block name error");

        // Block binding + parameters.
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                cam_idx,
                webgl::GL_UNIFORM_BLOCK_BINDING,
            ),
            0 as i32,
            "default block binding == 0",
        );
        webgl::uniform_block_binding(ctx, prog, cam_idx, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "uniform_block_binding ok");
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                cam_idx,
                webgl::GL_UNIFORM_BLOCK_BINDING,
            ),
            4 as i32,
            "updated block binding == 4",
        );
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                cam_idx,
                webgl::GL_UNIFORM_BLOCK_DATA_SIZE,
            ),
            80 as i32,
            "CameraBlock size == 80",
        );
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                cam_idx,
                webgl::GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS,
            ),
            2 as i32,
            "CameraBlock uniform count == 2",
        );
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                cam_idx,
                webgl::GL_UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER,
            ),
            1 as i32,
            "CameraBlock ref by VS",
        );
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                mat_idx,
                webgl::GL_UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER,
            ),
            0 as i32,
            "MaterialBlock not ref by VS",
        );
        sub.assert_eq(
            webgl::get_active_uniform_block_parameter(
                ctx,
                prog,
                mat_idx,
                webgl::GL_UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER,
            ),
            1 as i32,
            "MaterialBlock ref by FS",
        );

        // Block active uniform indices.
        var blk_u: u32[4] = [0; 4];
        let blk_n = webgl::get_active_uniform_block_indices(ctx, prog, cam_idx, blk_u[..]);
        sub.assert_eq(blk_n, 2 as i32, "CameraBlock active uniform indices count == 2");

        // get_uniform_indices (including Block.member syntax + missing uniform).
        var qnames: (const u8[:])[5] = [
            "u_view",
            "u_eye",
            "u_scale",
            "MaterialBlock.u_albedo",
            "u_missing",
        ];
        var uidx: u32[5] = [0; 5];
        sub.assert_true(
            webgl::get_uniform_indices(ctx, prog, qnames[..], uidx[..]),
            "get_uniform_indices ok",
        );
        sub.assert_eq(uidx[0], blk_u[0], "u_view index matches block index 0");
        sub.assert_eq(uidx[1], blk_u[1], "u_eye index matches block index 1");
        sub.assert_true(uidx[2] != webgl::GL_INVALID_INDEX, "u_scale found");
        sub.assert_true(uidx[3] != webgl::GL_INVALID_INDEX, "MaterialBlock.u_albedo found");
        sub.assert_eq(uidx[4], webgl::GL_INVALID_INDEX, "u_missing INVALID_INDEX");

        // get_active_uniforms on first 3 valid indices.
        var params: i32[3] = [0; 3];
        sub.assert_true(
            webgl::get_active_uniforms(ctx, prog, uidx[0..3], webgl::GL_UNIFORM_TYPE, params[..]),
            "get_active_uniforms TYPE ok",
        );
        sub.assert_eq(params[0] as i64, webgl::GL_FLOAT_MAT4 as i64, "u_view is MAT4");
        sub.assert_eq(params[1] as i64, webgl::GL_FLOAT_VEC4 as i64, "u_eye is VEC4");
        sub.assert_eq(params[2] as i64, webgl::GL_FLOAT as i64, "u_scale is FLOAT");

        sub.assert_true(
            webgl::get_active_uniforms(ctx, prog, uidx[0..3], webgl::GL_UNIFORM_OFFSET, params[..]),
            "get_active_uniforms OFFSET ok",
        );
        sub.assert_eq(params[0], 0 as i32, "u_view offset == 0");
        sub.assert_eq(params[1], 64 as i32, "u_eye offset == 64");
        sub.assert_eq(params[2], -1 as i32, "standalone u_scale offset == -1");

        sub.assert_true(
            webgl::get_active_uniforms(
                ctx,
                prog,
                uidx[0..3],
                webgl::GL_UNIFORM_MATRIX_STRIDE,
                params[..],
            ),
            "get_active_uniforms MATRIX_STRIDE ok",
        );
        sub.assert_eq(params[0], 16 as i32, "u_view matrix stride == 16");
        sub.assert_eq(params[1], 0 as i32, "u_eye matrix stride == 0");

        sub.assert_true(
            webgl::get_active_uniforms(
                ctx,
                prog,
                uidx[0..3],
                webgl::GL_UNIFORM_IS_ROW_MAJOR,
                params[..],
            ),
            "get_active_uniforms IS_ROW_MAJOR ok",
        );
        sub.assert_eq(params[0], 0 as i32, "column-major default");

        // Error checks on UBO queries.
        webgl::uniform_block_binding(ctx, prog, cam_idx, 32);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "binding >= 32 rejected");
        webgl::uniform_block_binding(ctx, prog, 99, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob block_index rejected");
        let _ = webgl::get_active_uniform_block_parameter(ctx, prog, cam_idx, 0xDEAD);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid block pname");
        sub.assert_false(
            webgl::get_active_uniforms(ctx, prog, uidx[0..3], 0xDEAD, params[..]),
            "invalid active uniform pname fails",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid active uniform pname");

        // get_frag_data_location.
        sub.assert_eq(
            webgl::get_frag_data_location(ctx, prog, "fragColor"),
            0 as i32,
            "fragColor location == 0",
        );
        sub.assert_eq(
            webgl::get_frag_data_location(ctx, prog, "fragNormal"),
            2 as i32,
            "fragNormal location == 2",
        );
        sub.assert_eq(
            webgl::get_frag_data_location(ctx, prog, "nonexistent"),
            -1 as i32,
            "missing frag output == -1",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_attribs_and_range_draw(t: lit::T&) {
    t.run("vertex_attrib_divisor, vertex_attrib_ipointer, and draw_range_elements") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits { max_draw_count: 32, .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        // Divisor on default VAO and custom VAO.
        webgl::vertex_attrib_divisor(ctx, 0, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "default VAO divisor ok");
        sub.assert_eq(ctx.default_vao_attribs[0].divisor, 2 as u32, "default VAO divisor stored");

        let vao = webgl::create_vertex_array(ctx);
        webgl::bind_vertex_array(ctx, vao);
        webgl::vertex_attrib_divisor(ctx, 1, 4);
        sub.assert_eq(
            webgl::get_vertex_attrib_i32(ctx, 1, webgl::GL_VERTEX_ATTRIB_ARRAY_DIVISOR),
            4 as i32,
            "VAO divisor queried",
        );
        webgl::vertex_attrib_divisor(ctx, 16, 1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "divisor index >= 16 rejected");

        // Per WebGL 2.0 spec, vertex_attrib_ipointer without ARRAY_BUFFER succeeds only when offset == 0.
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 8, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_NO_ERROR,
            "ipointer without VBO and offset == 0 ok",
        );
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 8, 4);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "ipointer without VBO and non-zero offset rejected",
        );

        let vbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
        webgl::buffer_data_alloc(ctx, webgl::GL_ARRAY_BUFFER, 64, webgl::GL_STATIC_DRAW);

        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 8, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "ipointer GL_INT ok");
        sub.assert_eq(
            webgl::get_vertex_attrib_i32(ctx, 1, webgl::GL_VERTEX_ATTRIB_ARRAY_INTEGER),
            1 as i32,
            "attrib marked integer",
        );
        sub.assert_eq(
            webgl::get_vertex_attrib_i32(ctx, 1, webgl::GL_VERTEX_ATTRIB_ARRAY_TYPE) as i64,
            webgl::GL_INT as i64,
            "attrib type GL_INT",
        );

        webgl::vertex_attrib_ipointer(ctx, 2, 4, webgl::GL_UNSIGNED_SHORT, 8, 0);
        webgl::vertex_attrib_ipointer(ctx, 3, 1, webgl::GL_BYTE, 0, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "additional integer types ok");

        // Reject float, bad size/stride, misaligned offset/stride.
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_FLOAT, 8, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "GL_FLOAT rejected by ipointer");
        webgl::vertex_attrib_ipointer(ctx, 1, 5, webgl::GL_INT, 8, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "size 5 rejected");
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 256, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "stride 256 rejected");
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 8, 2);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "misaligned offset rejected",
        );
        webgl::vertex_attrib_ipointer(ctx, 1, 2, webgl::GL_INT, 6, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "misaligned stride rejected",
        );

        // draw_range_elements validation.
        let prog = make_linked_webgl2_program(
            ctx,
            "attribute vec3 p; void main() { gl_Position = vec4(p, 1.0); }",
            "void main() { gl_FragColor = vec4(1.0); }",
        );
        let ebo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
        webgl::buffer_data_alloc(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 12, webgl::GL_STATIC_DRAW);

        // No program bound yet.
        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 0, 5, 6, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "draw_range without program rejected",
        );

        webgl::use_program(ctx, prog);
        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 0, 5, 6, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "valid draw_range_elements ok");

        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 6, 3, 6, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "start > end rejected");

        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 0, 5, 7, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "EBO out-of-bounds rejected",
        );

        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 0, 5, 4, webgl::GL_UNSIGNED_SHORT, 1);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "misaligned EBO offset rejected",
        );

        // Grow EBO so count=64 is in-bounds for the EBO and specifically hits max_draw_count.
        webgl::buffer_data_alloc(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, 256, webgl::GL_STATIC_DRAW);
        webgl::draw_range_elements(ctx, webgl::GL_TRIANGLES, 0, 5, 64, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "count > max_draw_count rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_queries_and_sync(t: lit::T&) {
    t.run("WebGL 2.0 Queries Lifecycle, Conflicts, Limits, and Stale Handles") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits { max_queries: 2, .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let q1 = webgl::create_query(ctx);
        let q2 = webgl::create_query(ctx);
        let q3 = webgl::create_query(ctx);
        sub.assert_true(q1 != 0 && q2 != 0, "two queries created");
        sub.assert_eq(q3, 0 as u32, "max_queries ceiling enforced");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "query OOM error");
        sub.assert_false(webgl::is_query(ctx, q1), "is_query false before first begin");
        sub.assert_false(webgl::is_query(ctx, 0), "is_query(0) false");

        sub.assert_eq(
            webgl::get_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, webgl::GL_CURRENT_QUERY),
            0 as u32,
            "no active query initially",
        );
        webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, q1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "begin_query ok");
        sub.assert_true(webgl::is_query(ctx, q1), "is_query true after begin");
        sub.assert_eq(
            webgl::get_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, webgl::GL_CURRENT_QUERY),
            q1,
            "current query matches q1",
        );

        // Occlusion targets are mutually exclusive; TF target is independent.
        webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED_CONSERVATIVE, q2);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "conflicting occlusion query rejected",
        );
        webgl::begin_query(ctx, webgl::GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN, q2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "TF query runs in parallel");

        // Querying an active query fails.
        let _ = webgl::get_query_parameter(ctx, q1, webgl::GL_QUERY_RESULT);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "get_query_parameter while active rejected",
        );

        // End queries and verify deterministic completion.
        webgl::end_query(ctx, webgl::GL_ANY_SAMPLES_PASSED);
        webgl::end_query(ctx, webgl::GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "end_query ok");
        sub.assert_eq(
            webgl::get_query_parameter(ctx, q1, webgl::GL_QUERY_RESULT_AVAILABLE),
            webgl::GL_TRUE,
            "result available after end",
        );
        sub.assert_eq(
            webgl::get_query_parameter(ctx, q1, webgl::GL_QUERY_RESULT),
            0 as u32,
            "deterministic software result == 0",
        );

        // Reusing q1 with another target fails; ending with none active fails.
        webgl::begin_query(ctx, webgl::GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN, q1);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "query target mismatch rejected",
        );
        webgl::end_query(ctx, webgl::GL_ANY_SAMPLES_PASSED);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "end_query with none active rejected",
        );

        // Delete & stale handle rejection + slot reclamation.
        webgl::delete_query(ctx, q1);
        sub.assert_false(webgl::is_query(ctx, q1), "deleted query is_query false");
        let q4 = webgl::create_query(ctx);
        sub.assert_true(q4 != 0 && q4 != q1, "slot reused with new generation");
        webgl::begin_query(ctx, webgl::GL_ANY_SAMPLES_PASSED, q1);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "stale query handle rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };

    t.run("WebGL 2.0 Fence Sync Lifecycle, Wait, Limits, and Stale Handles") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits { max_syncs: 2, .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let s1 = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
        let s2 = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
        let s3 = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
        sub.assert_true(s1 != 0 && s2 != 0, "two syncs created");
        sub.assert_eq(s3, 0 as u32, "max_syncs ceiling enforced");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "sync OOM error");
        sub.assert_true(webgl::is_sync(ctx, s1), "is_sync true");
        sub.assert_false(webgl::is_sync(ctx, 0), "is_sync(0) false");

        // Sync parameters.
        sub.assert_eq(
            webgl::get_sync_parameter(ctx, s1, webgl::GL_OBJECT_TYPE),
            webgl::GL_SYNC_FENCE,
            "OBJECT_TYPE == SYNC_FENCE",
        );
        sub.assert_eq(
            webgl::get_sync_parameter(ctx, s1, webgl::GL_SYNC_CONDITION),
            webgl::GL_SYNC_GPU_COMMANDS_COMPLETE,
            "SYNC_CONDITION matches",
        );
        sub.assert_eq(
            webgl::get_sync_parameter(ctx, s1, webgl::GL_SYNC_FLAGS),
            0 as u32,
            "SYNC_FLAGS == 0",
        );
        sub.assert_eq(
            webgl::get_sync_parameter(ctx, s1, webgl::GL_SYNC_STATUS),
            webgl::GL_SIGNALED,
            "SoftwareNull sync signaled",
        );

        // Wait calls + validation.
        sub.assert_eq(
            webgl::client_wait_sync(ctx, s1, webgl::GL_SYNC_FLUSH_COMMANDS_BIT, 1000),
            webgl::GL_ALREADY_SIGNALED,
            "client_wait_sync already signaled",
        );
        sub.assert_eq(
            webgl::client_wait_sync(ctx, s1, 0x2, 0),
            webgl::GL_WAIT_FAILED,
            "invalid client_wait_sync flags rejected",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "client_wait_sync flags error");

        webgl::wait_sync(ctx, s1, 0, webgl::GL_TIMEOUT_IGNORED);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "wait_sync ok");
        webgl::wait_sync(ctx, s1, 0, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "wait_sync requires TIMEOUT_IGNORED",
        );

        // Invalid fence_sync args.
        sub.assert_eq(webgl::fence_sync(ctx, 0xDEAD, 0), 0 as u32, "invalid sync condition");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid condition enum");
        sub.assert_eq(
            webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 1),
            0 as u32,
            "non-zero sync flags rejected",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "non-zero flags error");

        // Delete & stale handle rejection.
        webgl::delete_sync(ctx, s1);
        sub.assert_false(webgl::is_sync(ctx, s1), "deleted sync is_sync false");
        let s4 = webgl::fence_sync(ctx, webgl::GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
        sub.assert_true(s4 != 0 && s4 != s1, "sync slot reused with bumped generation");
        let _ = webgl::get_sync_parameter(ctx, s1, webgl::GL_SYNC_STATUS);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "stale sync rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_transform_feedback(t: lit::T&) {
    t.run("Transform Feedback Varyings, State Machine, Limits, and Stale Handles") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits { max_tfbs: 2, .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        // Program with TF varyings set before link.
        let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
        webgl::shader_source(
            ctx,
            vs,
            "#version 300 es\nin vec3 a_pos;\nout vec3 v_world;\nvoid main() { v_world = a_pos; gl_Position = vec4(a_pos, 1.0); }",
        );
        webgl::shader_source(
            ctx,
            fs,
            "#version 300 es\nprecision mediump float;\nout vec4 fragColor;\nvoid main() { fragColor = vec4(1.0); }",
        );
        let _ = webgl::compile_shader(ctx, vs);
        let _ = webgl::compile_shader(ctx, fs);
        let prog = webgl::create_program(ctx);
        webgl::attach_shader(ctx, prog, vs);
        webgl::attach_shader(ctx, prog, fs);

        var vars: (const u8[:])[2] = ["v_world", "gl_Position"];
        webgl::transform_feedback_varyings(ctx, prog, vars[..], webgl::GL_INTERLEAVED_ATTRIBS);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "transform_feedback_varyings ok");
        sub.assert_true(webgl::link_program(ctx, prog), "program linked with TF varyings");

        var vsz:   i32     = 0;
        var vtype: u32     = 0;
        var vname: u8[>..] = [];
        sub.assert_true(
            webgl::get_transform_feedback_varying(ctx, prog, 0, vsz, vtype, vname),
            "get TF varying 0 ok",
        );
        sub.assert_eq(vname[..], "v_world", "varying 0 name");
        sub.assert_eq(vsz, 1 as i32, "varying 0 size");
        sub.assert_eq(vtype, webgl::GL_FLOAT_VEC3, "varying 0 type VEC3");

        sub.assert_true(
            webgl::get_transform_feedback_varying(ctx, prog, 1, vsz, vtype, vname),
            "get TF varying 1 ok",
        );
        sub.assert_eq(vname[..], "gl_Position", "varying 1 name");
        sub.assert_eq(vtype, webgl::GL_FLOAT_VEC4, "varying 1 type VEC4");

        sub.assert_false(
            webgl::get_transform_feedback_varying(ctx, prog, 2, vsz, vtype, vname),
            "oob varying index fails",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob varying error");

        // TFB limits & lifecycle.
        let tf1 = webgl::create_transform_feedback(ctx);
        let tf2 = webgl::create_transform_feedback(ctx);
        let tf3 = webgl::create_transform_feedback(ctx);
        sub.assert_true(tf1 != 0 && tf2 != 0, "two TFBs created");
        sub.assert_eq(tf3, 0 as u32, "max_tfbs ceiling enforced");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "TFB OOM error");
        sub.assert_false(webgl::is_transform_feedback(ctx, tf1), "is_transform_feedback false before first bind");
        sub.assert_false(webgl::is_transform_feedback(ctx, 0), "is_transform_feedback(0) false");

        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf1);
        sub.assert_true(webgl::is_transform_feedback(ctx, tf1), "is_transform_feedback true after bind");
        webgl::use_program(ctx, prog);

        // Invalid primitive mode and invalid state transitions before begin.
        webgl::begin_transform_feedback(ctx, webgl::GL_TRIANGLE_STRIP);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "TRIANGLE_STRIP rejected");
        webgl::pause_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "pause before begin fails");
        webgl::end_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "end before begin fails");

        // Active -> locked rebind/delete/buffer-bind -> pause -> rebind allowed -> resume -> end.
        webgl::begin_transform_feedback(ctx, webgl::GL_TRIANGLES);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "begin_transform_feedback ok");

        webgl::begin_transform_feedback(ctx, webgl::GL_POINTS);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double begin fails");
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf2);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "rebind while active & unpaused fails",
        );
        webgl::delete_transform_feedback(ctx, tf1);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "delete active TFB fails",
        );

        let tb = webgl::create_buffer(ctx);
        webgl::bind_buffer_base(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, 0, tb);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "bind_buffer_base TFB while active fails",
        );

        webgl::pause_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "pause ok");
        webgl::pause_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double pause fails");

        // Rebind while paused is legal per WebGL 2.0 spec.
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "rebind while paused ok");
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf1);

        webgl::resume_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "resume ok");
        webgl::resume_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double resume fails");

        webgl::end_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "end ok");
        webgl::end_transform_feedback(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double end fails");

        // Delete & stale handle rejection + slot reuse.
        webgl::delete_transform_feedback(ctx, tf1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "delete inactive TFB ok");
        sub.assert_false(webgl::is_transform_feedback(ctx, tf1), "deleted TFB is_tfb false");
        let tf4 = webgl::create_transform_feedback(ctx);
        sub.assert_true(tf4 != 0 && tf4 != tf1, "TFB slot reused with bumped generation");
        webgl::bind_transform_feedback(ctx, webgl::GL_TRANSFORM_FEEDBACK, tf1);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "stale TFB handle rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn main() {
    var runner = lit::new_runner("goose-webgl WebGL 2.0 Features Suite", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. Buffer Copy, Readback & Indexed Bindings", test_buffer_copy_and_readback);
    lit::run_case(runner, "2. UBO Introspection & FragData", test_ubos_and_frag_data);
    lit::run_case(runner, "3. Instancing Divisor, Integer Attribs & Range Draw", test_attribs_and_range_draw);
    lit::run_case(runner, "4. Queries & Fence Sync", test_queries_and_sync);
    lit::run_case(runner, "5. Transform Feedback", test_transform_feedback);
    let ok = lit::finish(runner);
    assert(ok);
}
