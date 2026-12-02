// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Verification suite for foundation bugfixes and WebGL 1.0/2.0 pipeline state,
// masks, blending, stencil, rasterization, pixel store, shader/program
// introspection, uniforms, generic vertex attributes, is* predicates,
// get* state/object queries, context attributes, and extensions.
//
// RUN: goose build -o %t.exe %s
// RUN: %t.exe
import std;
import webgl from "..";
import lit from "github.com/Lemon4ksan/goose-lit@v0.1.0";

fn test_foundation_bugfixes(t: lit::T&) {
    t.run("All 8 Buffer Targets & ELEMENT_ARRAY_BUFFER Separation") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let b_arr = webgl::create_buffer(ctx);
        let b_ebo = webgl::create_buffer(ctx);
        let b_ubo = webgl::create_buffer(ctx);
        let b_cr = webgl::create_buffer(ctx);
        let b_cw = webgl::create_buffer(ctx);
        let b_pp = webgl::create_buffer(ctx);
        let b_pu = webgl::create_buffer(ctx);
        let b_tf = webgl::create_buffer(ctx);

        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, b_arr);
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, b_ebo);
        webgl::bind_buffer(ctx, webgl::GL_UNIFORM_BUFFER, b_ubo);
        webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, b_cr);
        webgl::bind_buffer(ctx, webgl::GL_COPY_WRITE_BUFFER, b_cw);
        webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, b_pp);
        webgl::bind_buffer(ctx, webgl::GL_PIXEL_UNPACK_BUFFER, b_pu);
        webgl::bind_buffer(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER, b_tf);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "all 8 buffer targets bind ok");

        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_ARRAY_BUFFER_BINDING),
            b_arr as! i32,
            "ARRAY_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER_BINDING),
            b_ebo as! i32,
            "ELEMENT_ARRAY_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_UNIFORM_BUFFER_BINDING),
            b_ubo as! i32,
            "UNIFORM_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_COPY_READ_BUFFER_BINDING),
            b_cr as! i32,
            "COPY_READ_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_COPY_WRITE_BUFFER_BINDING),
            b_cw as! i32,
            "COPY_WRITE_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_PIXEL_PACK_BUFFER_BINDING),
            b_pp as! i32,
            "PIXEL_PACK_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_PIXEL_UNPACK_BUFFER_BINDING),
            b_pu as! i32,
            "PIXEL_UNPACK_BUFFER_BINDING",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_TRANSFORM_FEEDBACK_BUFFER_BINDING),
            b_tf as! i32,
            "TRANSFORM_FEEDBACK_BUFFER_BINDING",
        );

        // WebGL 2.0 §5.1 separation: EBO cannot bind to other targets and vice versa.
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, b_ebo);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "EBO rejected on ARRAY_BUFFER",
        );
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, b_arr);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "ARRAY_BUFFER rejected on ELEMENT_ARRAY_BUFFER",
        );

        // Other non-EBO targets CAN share buffers freely.
        webgl::bind_buffer(ctx, webgl::GL_COPY_READ_BUFFER, b_arr);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "ARRAY_BUFFER allowed on COPY_READ");

        // Zero-initialized buffer_data_alloc + get_buffer_parameter.
        webgl::buffer_data_alloc(ctx, webgl::GL_PIXEL_PACK_BUFFER, 64, webgl::GL_DYNAMIC_READ);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "buffer_data_alloc ok");
        sub.assert_eq(
            webgl::get_buffer_parameter(ctx, webgl::GL_PIXEL_PACK_BUFFER, webgl::GL_BUFFER_SIZE),
            64 as i64,
            "GL_BUFFER_SIZE matches",
        );
        sub.assert_eq(
            webgl::get_buffer_parameter(ctx, webgl::GL_PIXEL_PACK_BUFFER, webgl::GL_BUFFER_USAGE),
            webgl::GL_DYNAMIC_READ as i64,
            "GL_BUFFER_USAGE matches",
        );

        webgl::webgl_destroy_context(ctx);
    };

    t.run("Cubemap & Mipmap Leak-Free VRAM Accounting") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );
        let base_vram = ctx.vram_bytes;

        let cube = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_CUBE_MAP, cube);
        var face_px: u8[64] = [0xAA; 64]; // 4x4 RGBA8 = 64 bytes per face
        for f in 6 {
            let target = webgl::GL_TEXTURE_CUBE_MAP_POSITIVE_X + (f as! u32);
            webgl::tex_image_2d(
                ctx,
                target,
                0,
                webgl::GL_RGBA,
                4,
                4,
                0,
                webgl::GL_RGBA,
                webgl::GL_UNSIGNED_BYTE,
                face_px[..],
            );
        }
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "6 cubemap faces uploaded");
        sub.assert_eq(ctx.vram_bytes, base_vram + 6 * 64, "all 6 faces accounted in VRAM");

        // Re-uploading a face must not leak VRAM.
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_CUBE_MAP_POSITIVE_X,
            0,
            webgl::GL_RGBA,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            face_px[..],
        );
        sub.assert_eq(ctx.vram_bytes, base_vram + 6 * 64, "re-upload face does not leak VRAM");

        // generate_mipmap accounts for 2x2 (16B) + 1x1 (4B) = 20B per face * 6 = 120B.
        webgl::generate_mipmap(ctx, webgl::GL_TEXTURE_CUBE_MAP);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "generate_mipmap ok");
        sub.assert_eq(ctx.vram_bytes, base_vram + 6 * (64 + 16 + 4), "mip chain VRAM accounted");

        // Repeat generate_mipmap does not double-charge VRAM.
        webgl::generate_mipmap(ctx, webgl::GL_TEXTURE_CUBE_MAP);
        sub.assert_eq(ctx.vram_bytes, base_vram + 6 * (64 + 16 + 4), "repeat mipmap no leak");

        webgl::delete_texture(ctx, cube);
        sub.assert_eq(ctx.vram_bytes, base_vram, "delete_texture refunds all face+mip VRAM");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("DrawArrays VBO Bounds, FBO Detach on Delete, and FBO Readback Dims") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 4, 4, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
        webgl::shader_source(ctx, vs, "attribute vec3 a_pos; void main() { gl_Position = vec4(a_pos, 1.0); }");
        webgl::shader_source(ctx, fs, "void main() { gl_FragColor = vec4(1.0); }");
        sub.assert_true(webgl::compile_shader(ctx, vs), "vs compile");
        sub.assert_true(webgl::compile_shader(ctx, fs), "fs compile");
        let prog = webgl::create_program(ctx);
        webgl::attach_shader(ctx, prog, vs);
        webgl::attach_shader(ctx, prog, fs);
        sub.assert_true(webgl::link_program(ctx, prog), "prog link");
        webgl::use_program(ctx, prog);

        // VBO with 3 vertices * 12 bytes = 36 bytes.
        let vbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
        webgl::buffer_data_alloc(ctx, webgl::GL_ARRAY_BUFFER, 36, webgl::GL_STATIC_DRAW);
        webgl::enable_vertex_attrib_array(ctx, 0);
        webgl::vertex_attrib_pointer(ctx, 0, 3, webgl::GL_FLOAT, false, 12, 0);

        webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 3);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "in-bounds draw_arrays ok");

        webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 4);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "out-of-bounds draw_arrays VBO rejected",
        );
        webgl::draw_arrays_instanced(ctx, webgl::GL_TRIANGLES, 1, 3, 2);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "out-of-bounds draw_arrays_instanced VBO rejected",
        );

        // User FBO with 8x8 RGBA texture (larger than 4x4 default FB) + empty-slice zero-init.
        let fbo = webgl::create_framebuffer(ctx);
        let tex = webgl::create_texture(ctx);
        let rbo = webgl::create_renderbuffer(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        let empty: const u8[:] = "";
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA,
            8,
            8,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            empty,
        );
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            tex,
            0,
        );
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH24_STENCIL8, 8, 8);
        webgl::framebuffer_renderbuffer(
            ctx,
            webgl::GL_FRAMEBUFFER,
            webgl::GL_DEPTH_STENCIL_ATTACHMENT,
            webgl::GL_RENDERBUFFER,
            rbo,
        );
        sub.assert_eq(
            webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
            webgl::GL_FRAMEBUFFER_COMPLETE,
            "8x8 FBO complete",
        );

        // Empty-uploaded texture reads back as zeroes; clearing updates 8x8 user FBO.
        var px8: u8[256] = [99; 256];
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 8, 8, px8[..]), "8x8 FBO readback ok");
        sub.assert_eq(px8[0], 0 as u8, "empty tex_image_2d zero-initialized");

        webgl::clear_color(ctx, 0.0, 1.0, 0.0, 1.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 8, 8, px8[..]), "cleared 8x8 readback");
        sub.assert_eq(px8[1], 255 as u8, "user FBO cleared G=255");
        sub.assert_eq(px8[253], 255 as u8, "user FBO (7,7) G=255");

        // Deleting texture & RBO detaches them from bound FBO.
        webgl::delete_texture(ctx, tex);
        sub.assert_eq(
            webgl::get_framebuffer_attachment_parameter(
                ctx,
                webgl::GL_FRAMEBUFFER,
                webgl::GL_COLOR_ATTACHMENT0,
                webgl::GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE,
            ),
            webgl::GL_NONE as! i32,
            "deleted texture detached from FBO",
        );
        webgl::delete_renderbuffer(ctx, rbo);
        sub.assert_eq(
            webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
            webgl::GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT,
            "FBO incomplete after deleting all attachments",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_masks_blend_stencil_raster_and_pixel_store(t: lit::T&) {
    t.run("Color/Depth/Stencil Masks & Software Clear ColorMask") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 2, 2, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        webgl::clear_color(ctx, 1.0, 1.0, 1.0, 1.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);

        webgl::color_mask(ctx, true, false, true, false);
        webgl::clear_color(ctx, 0.0, 0.0, 0.0, 0.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
        var px: u8[16] = [0; 16];
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 2, 2, px[..]), "readback after color_mask");
        sub.assert_eq(px[0], 0 as u8, "masked R cleared to 0");
        sub.assert_eq(px[1], 255 as u8, "masked G preserved at 255");
        sub.assert_eq(px[2], 0 as u8, "masked B cleared to 0");
        sub.assert_eq(px[3], 255 as u8, "masked A preserved at 255");

        var cm: i32[4] = [0; 4];
        sub.assert_eq(webgl::get_parameter_iv(ctx, webgl::GL_COLOR_WRITEMASK, cm[..]), 4, "COLOR_WRITEMASK len");
        sub.assert_eq(cm[0], 1, "cm R=1");
        sub.assert_eq(cm[1], 0, "cm G=0");
        sub.assert_eq(cm[2], 1, "cm B=1");
        sub.assert_eq(cm[3], 0, "cm A=0");

        webgl::depth_mask(ctx, false);
        sub.assert_false(webgl::get_parameter_bool(ctx, webgl::GL_DEPTH_WRITEMASK), "depth_mask=false");

        webgl::stencil_mask(ctx, 0x0F);
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_WRITEMASK), 0x0F, "front mask");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_BACK_WRITEMASK), 0x0F, "back mask");
        webgl::stencil_mask_separate(ctx, webgl::GL_BACK, 0xF0);
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_WRITEMASK), 0x0F, "front unchanged");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_BACK_WRITEMASK), 0xF0, "back updated");
        webgl::stencil_mask_separate(ctx, 0xDEAD, 0xFF);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "invalid face in stencil_mask_separate");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("Blend, Stencil, Rasterization, Hints & PixelStorei") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 4, 4, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        webgl::blend_color(ctx, 0.25, 0.5, 0.75, 1.0);
        webgl::blend_equation(ctx, webgl::GL_FUNC_SUBTRACT);
        webgl::blend_equation_separate(ctx, webgl::GL_MIN, webgl::GL_MAX);
        webgl::blend_func_separate(
            ctx,
            webgl::GL_SRC_ALPHA,
            webgl::GL_ONE_MINUS_SRC_ALPHA,
            webgl::GL_ONE,
            webgl::GL_ZERO,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "blend calls ok");
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_BLEND_EQUATION_RGB),
            webgl::GL_MIN as! i32,
            "BLEND_EQUATION_RGB",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_BLEND_EQUATION_ALPHA),
            webgl::GL_MAX as! i32,
            "BLEND_EQUATION_ALPHA",
        );
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_BLEND_SRC_ALPHA),
            webgl::GL_ONE as! i32,
            "BLEND_SRC_ALPHA",
        );
        var bc: f32[4] = [0.0; 4];
        sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_BLEND_COLOR, bc[..]), 4, "BLEND_COLOR");
        sub.assert_eq(bc[0], 0.25 as f32, "bc R");
        sub.assert_eq(bc[2], 0.75 as f32, "bc B");

        webgl::stencil_func(ctx, webgl::GL_EQUAL, 2, 0xFF);
        webgl::stencil_func_separate(ctx, webgl::GL_BACK, webgl::GL_NOTEQUAL, 5, 0x0F);
        webgl::stencil_op(ctx, webgl::GL_KEEP, webgl::GL_REPLACE, webgl::GL_INCR);
        webgl::stencil_op_separate(ctx, webgl::GL_BACK, webgl::GL_DECR, webgl::GL_INVERT, webgl::GL_INCR_WRAP);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "stencil calls ok");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_FUNC), webgl::GL_EQUAL as! i32, "stencil front func");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_REF), 2, "stencil front ref");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_BACK_FUNC), webgl::GL_NOTEQUAL as! i32, "stencil back func");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_BACK_REF), 5, "stencil back ref");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_PASS_DEPTH_PASS), webgl::GL_INCR as! i32, "stencil front zpass");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_STENCIL_BACK_PASS_DEPTH_PASS), webgl::GL_INCR_WRAP as! i32, "stencil back zpass");

        webgl::depth_range(ctx, 0.2, 0.8);
        var dr: f32[2] = [0.0; 2];
        sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_DEPTH_RANGE, dr[..]), 2, "DEPTH_RANGE");
        sub.assert_eq(dr[0], 0.2 as f32, "depth_near");
        sub.assert_eq(dr[1], 0.8 as f32, "depth_far");
        webgl::depth_range(ctx, 0.9, 0.1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "depth_range near > far rejected");

        webgl::line_width(ctx, 2.5);
        sub.assert_eq(webgl::get_parameter_f32(ctx, webgl::GL_LINE_WIDTH), 2.5 as f32, "LINE_WIDTH");
        webgl::line_width(ctx, 0.0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "line_width <= 0 rejected");

        webgl::polygon_offset(ctx, 1.5, 2.0);
        sub.assert_eq(webgl::get_parameter_f32(ctx, webgl::GL_POLYGON_OFFSET_FACTOR), 1.5 as f32, "polygon offset factor");
        sub.assert_eq(webgl::get_parameter_f32(ctx, webgl::GL_POLYGON_OFFSET_UNITS), 2.0 as f32, "polygon offset units");

        webgl::sample_coverage(ctx, 0.5, true);
        sub.assert_eq(webgl::get_parameter_f32(ctx, webgl::GL_SAMPLE_COVERAGE_VALUE), 0.5 as f32, "sample coverage value");
        sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_SAMPLE_COVERAGE_INVERT), "sample coverage invert");

        webgl::hint(ctx, webgl::GL_GENERATE_MIPMAP_HINT, webgl::GL_NICEST);
        webgl::hint(ctx, webgl::GL_FRAGMENT_SHADER_DERIVATIVE_HINT, webgl::GL_FASTEST);
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_GENERATE_MIPMAP_HINT), webgl::GL_NICEST as! i32, "mipmap hint");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_FRAGMENT_SHADER_DERIVATIVE_HINT), webgl::GL_FASTEST as! i32, "deriv hint");
        webgl::flush(ctx);
        webgl::finish(ctx);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "hints/flush/finish ok");

        // Pixel store (GLES 2.0, GLES 3.0, and WebGL-only enums).
        webgl::pixel_storei(ctx, webgl::GL_PACK_ALIGNMENT, 1);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_ALIGNMENT, 8);
        webgl::pixel_storei(ctx, webgl::GL_PACK_ROW_LENGTH, 16);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, 32);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_PIXELS, 2);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_ROWS, 3);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_IMAGE_HEIGHT, 4);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_SKIP_IMAGES, 1);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL, 1);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL, 1);
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_COLORSPACE_CONVERSION_WEBGL, webgl::GL_NONE as! i32);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "pixel_storei valid ok");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_PACK_ALIGNMENT), 1, "PACK_ALIGNMENT");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_UNPACK_ALIGNMENT), 8, "UNPACK_ALIGNMENT");
        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_UNPACK_ROW_LENGTH), 32, "UNPACK_ROW_LENGTH");
        sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_UNPACK_FLIP_Y_WEBGL), "UNPACK_FLIP_Y_WEBGL");
        sub.assert_true(webgl::get_parameter_bool(ctx, webgl::GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL), "UNPACK_PREMULTIPLY_ALPHA_WEBGL");
        sub.assert_eq(
            webgl::get_parameter_i32(ctx, webgl::GL_UNPACK_COLORSPACE_CONVERSION_WEBGL),
            webgl::GL_NONE as! i32,
            "UNPACK_COLORSPACE_CONVERSION_WEBGL",
        );

        webgl::pixel_storei(ctx, webgl::GL_UNPACK_ALIGNMENT, 3);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "alignment=3 rejected");
        webgl::pixel_storei(ctx, webgl::GL_UNPACK_ROW_LENGTH, -1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "negative row length rejected");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_shaders_uniforms_and_vertex_attribs(t: lit::T&) {
    t.run("Shader/Program Introspection, bind_attrib_location, detach & validate") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
        let vs_src = "attribute vec3 a_pos; attribute vec2 a_uv; uniform mat4 u_mvp; uniform float u_time; void main() { gl_Position = u_mvp * vec4(a_pos, 1.0); }";
        let fs_src = "precision mediump float; uniform float u_time; uniform vec4 u_color; void main() { gl_FragColor = u_color * u_time; }";
        webgl::shader_source(ctx, vs, vs_src);
        webgl::shader_source(ctx, fs, fs_src);
        sub.assert_true(webgl::compile_shader(ctx, vs), "vs compile");
        sub.assert_true(webgl::compile_shader(ctx, fs), "fs compile");

        sub.assert_eq(
            webgl::get_shader_parameter(ctx, vs, webgl::GL_SHADER_TYPE),
            webgl::GL_VERTEX_SHADER as! i32,
            "SHADER_TYPE",
        );
        sub.assert_eq(webgl::get_shader_parameter(ctx, vs, webgl::GL_COMPILE_STATUS), 1, "COMPILE_STATUS");
        sub.assert_eq(webgl::get_shader_parameter(ctx, vs, webgl::GL_DELETE_STATUS), 0, "DELETE_STATUS");
        let _ = webgl::get_shader_parameter(ctx, vs, webgl::GL_SHADER_SOURCE_LENGTH);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_ENUM,
            "SHADER_SOURCE_LENGTH rejected per WebGL spec",
        );

        var src_out: u8[>..] = [];
        sub.assert_true(webgl::get_shader_source(ctx, vs, src_out), "get_shader_source ok");
        sub.assert_eq(src_out[..], vs_src, "shader source round-trip matches");

        var rmin: i32 = 0;
        var rmax: i32 = 0;
        var prec: i32 = 0;
        sub.assert_true(
            webgl::get_shader_precision_format(
                ctx,
                webgl::GL_FRAGMENT_SHADER,
                webgl::GL_HIGH_FLOAT,
                rmin,
                rmax,
                prec,
            ),
            "precision format ok",
        );
        sub.assert_eq(rmin, 127, "HIGH_FLOAT range_min");
        sub.assert_eq(prec, 23, "HIGH_FLOAT precision");

        let prog = webgl::create_program(ctx);
        webgl::attach_shader(ctx, prog, vs);
        webgl::attach_shader(ctx, prog, fs);
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ATTACHED_SHADERS), 2, "2 attached");

        var attached: u32[4] = [0; 4];
        sub.assert_eq(webgl::get_attached_shaders(ctx, prog, attached[..]), 2, "get_attached_shaders=2");
        sub.assert_eq(attached[0], vs, "attached[0] == vs");
        sub.assert_eq(attached[1], fs, "attached[1] == fs");

        webgl::detach_shader(ctx, prog, fs);
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ATTACHED_SHADERS), 1, "1 after detach");
        webgl::detach_shader(ctx, prog, fs);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double detach rejected");
        webgl::attach_shader(ctx, prog, fs);

        webgl::bind_attrib_location(ctx, prog, 0, "a_pos");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "bind_attrib_location ok");
        webgl::bind_attrib_location(ctx, prog, 0, "gl_VertexID");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "gl_ prefix rejected");

        sub.assert_true(webgl::link_program(ctx, prog), "link ok");
        sub.assert_true(webgl::validate_program(ctx, prog), "validate ok");
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_LINK_STATUS), 1, "LINK_STATUS");
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_VALIDATE_STATUS), 1, "VALIDATE_STATUS");
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ACTIVE_ATTRIBUTES), 2, "2 active attribs");
        sub.assert_eq(webgl::get_program_parameter(ctx, prog, webgl::GL_ACTIVE_UNIFORMS), 3, "3 deduplicated uniforms");

        var asz:   i32     = 0;
        var atp:   u32     = 0;
        var aname: u8[>..] = [];
        sub.assert_true(webgl::get_active_attrib(ctx, prog, 0, asz, atp, aname), "active attrib 0");
        sub.assert_eq(aname[..], "a_pos", "attrib 0 name");
        sub.assert_eq(atp, webgl::GL_FLOAT_VEC3, "attrib 0 type");
        sub.assert_eq(asz, 1, "attrib 0 size");

        var usz:   i32     = 0;
        var utp:   u32     = 0;
        var uname: u8[>..] = [];
        sub.assert_true(webgl::get_active_uniform(ctx, prog, 0, usz, utp, uname), "active uniform 0");
        sub.assert_eq(uname[..], "u_mvp", "uniform 0 name");
        sub.assert_eq(utp, webgl::GL_FLOAT_MAT4, "uniform 0 type");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("All Remaining Uniforms (1.0 + 2.0) & Generic Vertex Attributes") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
        webgl::shader_source(ctx, vs, "uniform mat4 u_m; void main() { gl_Position = vec4(0.0); }");
        webgl::shader_source(ctx, fs, "uniform vec4 u_c; void main() { gl_FragColor = u_c; }");
        sub.assert_true(webgl::compile_shader(ctx, vs), "vs");
        sub.assert_true(webgl::compile_shader(ctx, fs), "fs");
        let prog = webgl::create_program(ctx);
        webgl::attach_shader(ctx, prog, vs);
        webgl::attach_shader(ctx, prog, fs);
        sub.assert_true(webgl::link_program(ctx, prog), "link");
        webgl::use_program(ctx, prog);
        let loc = webgl::get_uniform_location(ctx, prog, "u_c");
        sub.assert_true(loc >= 0, "uniform loc found");

        var iv4: i32[4] = [1, 2, 3, 4];
        var fv4: f32[4] = [1.0, 2.0, 3.0, 4.0];
        var uv4: u32[4] = [10, 20, 30, 40];
        webgl::uniform2i(ctx, loc, 1, 2);
        webgl::uniform3i(ctx, loc, 1, 2, 3);
        webgl::uniform4i(ctx, loc, 1, 2, 3, 4);
        webgl::uniform1iv(ctx, loc, iv4[0..1]);
        webgl::uniform2iv(ctx, loc, iv4[0..2]);
        webgl::uniform3iv(ctx, loc, iv4[0..3]);
        webgl::uniform4iv(ctx, loc, iv4[..]);
        webgl::uniform1fv(ctx, loc, fv4[0..1]);
        webgl::uniform2fv(ctx, loc, fv4[0..2]);
        webgl::uniform3fv(ctx, loc, fv4[0..3]);
        webgl::uniform4fv(ctx, loc, fv4[..]);
        webgl::uniform1ui(ctx, loc, 1);
        webgl::uniform2ui(ctx, loc, 1, 2);
        webgl::uniform3ui(ctx, loc, 1, 2, 3);
        webgl::uniform4ui(ctx, loc, 1, 2, 3, 4);
        webgl::uniform1uiv(ctx, loc, uv4[0..1]);
        webgl::uniform2uiv(ctx, loc, uv4[0..2]);
        webgl::uniform3uiv(ctx, loc, uv4[0..3]);
        webgl::uniform4uiv(ctx, loc, uv4[..]);

        var m12: f32[12] = [0.0; 12];
        webgl::uniform_matrix2fv(ctx, loc, false, m12[0..4]);
        webgl::uniform_matrix3fv(ctx, loc, false, m12[0..9]);
        webgl::uniform_matrix2x3fv(ctx, loc, true, m12[0..6]);
        webgl::uniform_matrix3x2fv(ctx, loc, true, m12[0..6]);
        webgl::uniform_matrix2x4fv(ctx, loc, false, m12[0..8]);
        webgl::uniform_matrix4x2fv(ctx, loc, false, m12[0..8]);
        webgl::uniform_matrix3x4fv(ctx, loc, false, m12[..]);
        webgl::uniform_matrix4x3fv(ctx, loc, false, m12[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "all 27 uniform calls ok");

        // Bad slice multiple rejected.
        webgl::uniform_matrix3fv(ctx, loc, false, m12[0..5]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "bad matrix3fv slice rejected");

        // get_uniform_* readback.
        var gf: f32[4] = [1.0; 4];
        var gi: i32[4] = [1; 4];
        var gu: u32[4] = [1; 4];
        sub.assert_true(webgl::get_uniform_fv(ctx, prog, loc, gf[..]), "get_uniform_fv");
        sub.assert_true(webgl::get_uniform_iv(ctx, prog, loc, gi[..]), "get_uniform_iv");
        sub.assert_true(webgl::get_uniform_uiv(ctx, prog, loc, gu[..]), "get_uniform_uiv");

        // Generic vertex attributes f/fv/i4i/i4ui + get_vertex_attrib_*.
        webgl::vertex_attrib1f(ctx, 1, 2.0);
        webgl::vertex_attrib2f(ctx, 1, 2.0, 3.0);
        webgl::vertex_attrib3f(ctx, 1, 2.0, 3.0, 4.0);
        webgl::vertex_attrib4f(ctx, 1, 1.0, 2.0, 3.0, 4.0);
        webgl::vertex_attrib1fv(ctx, 2, fv4[0..1]);
        webgl::vertex_attrib2fv(ctx, 2, fv4[0..2]);
        webgl::vertex_attrib3fv(ctx, 2, fv4[0..3]);
        webgl::vertex_attrib4fv(ctx, 2, fv4[..]);
        webgl::vertex_attrib_i4i(ctx, 3, -1, -2, -3, -4);
        webgl::vertex_attrib_i4iv(ctx, 4, iv4[..]);
        webgl::vertex_attrib_i4ui(ctx, 5, 7, 8, 9, 10);
        webgl::vertex_attrib_i4uiv(ctx, 6, uv4[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "all generic vertex attribs ok");

        var af: f32[4] = [0.0; 4];
        var ai: i32[4] = [0; 4];
        var au: u32[4] = [0; 4];
        sub.assert_true(webgl::get_vertex_attrib_fv(ctx, 2, webgl::GL_CURRENT_VERTEX_ATTRIB, af[..]), "get_vertex_attrib_fv");
        sub.assert_eq(af[3], 4.0 as f32, "attrib 2 w=4.0");
        sub.assert_true(webgl::get_vertex_attrib_iv(ctx, 3, webgl::GL_CURRENT_VERTEX_ATTRIB, ai[..]), "get_vertex_attrib_iv");
        sub.assert_eq(ai[0], -1, "attrib 3 x=-1");
        sub.assert_true(webgl::get_vertex_attrib_uiv(ctx, 5, webgl::GL_CURRENT_VERTEX_ATTRIB, au[..]), "get_vertex_attrib_uiv");
        sub.assert_eq(au[3], 10 as u32, "attrib 5 w=10");

        let vbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
        webgl::enable_vertex_attrib_array(ctx, 0);
        webgl::vertex_attrib_pointer(ctx, 0, 3, webgl::GL_FLOAT, true, 16, 4);
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_BUFFER_BINDING), vbo as! i32, "attrib buffer");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_ENABLED), 1, "attrib enabled");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_SIZE), 3, "attrib size");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_STRIDE), 16, "attrib stride");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_TYPE), webgl::GL_FLOAT as! i32, "attrib type");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_NORMALIZED), 1, "attrib normalized");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_INTEGER), 0, "attrib integer");
        sub.assert_eq(webgl::get_vertex_attrib_i32(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_DIVISOR), 0, "attrib divisor");
        sub.assert_eq(webgl::get_vertex_attrib_offset(ctx, 0, webgl::GL_VERTEX_ATTRIB_ARRAY_POINTER), 4 as u64, "attrib offset");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_predicates_getters_and_extensions(t: lit::T&) {
    t.run("Context Attributes, Context Loss, Extensions & is* Predicates") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(webgl::is_context_lost(ctx), "uninitialized context reports lost");
        sub.assert_true(
            webgl::webgl_create_context(ctx, 16, 16, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );
        sub.assert_false(webgl::is_context_lost(ctx), "live context not lost");

        let attrs = webgl::get_context_attributes(ctx);
        sub.assert_true(attrs.alpha && attrs.depth && attrs.stencil, "default context attributes");

        var exts: u8[>..] = [];
        sub.assert_true(webgl::get_supported_extensions(ctx, exts), "supported extensions fetched");
        sub.assert_true(exts.len > 0, "extensions list non-empty");
        sub.assert_true(webgl::get_extension(ctx, "WEBGL_debug_renderer_info"), "known ext true");
        sub.assert_false(webgl::get_extension(ctx, "NONEXISTENT_EXTENSION"), "unknown ext false");

        sub.assert_true(webgl::is_enabled(ctx, webgl::GL_DITHER), "DITHER initially enabled");
        sub.assert_false(webgl::is_enabled(ctx, webgl::GL_BLEND), "BLEND initially disabled");
        webgl::enable(ctx, webgl::GL_RASTERIZER_DISCARD);
        sub.assert_true(webgl::is_enabled(ctx, webgl::GL_RASTERIZER_DISCARD), "RASTERIZER_DISCARD enabled");
        let _ = webgl::is_enabled(ctx, 0xDEAD);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "is_enabled invalid cap");

        let buf = webgl::create_buffer(ctx);
        let fbo = webgl::create_framebuffer(ctx);
        let prog = webgl::create_program(ctx);
        let rbo = webgl::create_renderbuffer(ctx);
        let sh = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let tex = webgl::create_texture(ctx);
        let vao = webgl::create_vertex_array(ctx);
        sub.assert_false(webgl::is_buffer(ctx, buf), "is_buffer false before first bind");
        sub.assert_false(webgl::is_framebuffer(ctx, fbo), "is_framebuffer false before first bind");
        sub.assert_true(webgl::is_program(ctx, prog), "is_program live");
        sub.assert_false(webgl::is_renderbuffer(ctx, rbo), "is_renderbuffer false before first bind");
        sub.assert_true(webgl::is_shader(ctx, sh), "is_shader live");
        sub.assert_false(webgl::is_texture(ctx, tex), "is_texture false before first bind");
        sub.assert_false(webgl::is_vertex_array(ctx, vao), "is_vertex_array false before first bind");

        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, buf);
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        webgl::bind_vertex_array(ctx, vao);
        sub.assert_true(webgl::is_buffer(ctx, buf), "is_buffer live after bind");
        sub.assert_true(webgl::is_framebuffer(ctx, fbo), "is_framebuffer live after bind");
        sub.assert_true(webgl::is_renderbuffer(ctx, rbo), "is_renderbuffer live after bind");
        sub.assert_true(webgl::is_texture(ctx, tex), "is_texture live after bind");
        sub.assert_true(webgl::is_vertex_array(ctx, vao), "is_vertex_array live after bind");
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, 0);
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, 0);
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, 0);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, 0);
        webgl::bind_vertex_array(ctx, 0);

        webgl::delete_buffer(ctx, buf);
        webgl::delete_framebuffer(ctx, fbo);
        webgl::delete_program(ctx, prog);
        webgl::delete_renderbuffer(ctx, rbo);
        webgl::delete_shader(ctx, sh);
        webgl::delete_texture(ctx, tex);
        webgl::delete_vertex_array(ctx, vao);
        sub.assert_false(webgl::is_buffer(ctx, buf), "is_buffer false after delete");
        sub.assert_false(webgl::is_framebuffer(ctx, fbo), "is_framebuffer false after delete");
        sub.assert_false(webgl::is_program(ctx, prog), "is_program false after delete");
        sub.assert_false(webgl::is_renderbuffer(ctx, rbo), "is_renderbuffer false after delete");
        sub.assert_false(webgl::is_shader(ctx, sh), "is_shader false after delete");
        sub.assert_false(webgl::is_texture(ctx, tex), "is_texture false after delete");
        sub.assert_false(webgl::is_vertex_array(ctx, vao), "is_vertex_array false after delete");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "is* queries produce no GL error");

        webgl::webgl_destroy_context(ctx);
        sub.assert_true(webgl::is_context_lost(ctx), "destroyed context reports lost");
    };

    t.run("getParameter*, getTexParameter*, getRenderbufferParameter & getFboAttachmentParameter") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 16, 12, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        var str_out: u8[>..] = [];
        sub.assert_true(webgl::get_parameter_str(ctx, webgl::GL_VENDOR, str_out), "GL_VENDOR");
        sub.assert_eq(str_out[..], "goose-webgl", "vendor string");
        sub.assert_true(webgl::get_parameter_str(ctx, webgl::GL_VERSION, str_out), "GL_VERSION");
        sub.assert_true(str_out.len > 0, "version string non-empty");
        sub.assert_true(webgl::get_parameter_str(ctx, webgl::GL_SHADING_LANGUAGE_VERSION, str_out), "GLSL version");
        sub.assert_true(webgl::get_extension(ctx, "WEBGL_debug_renderer_info"), "enable debug renderer info");
        sub.assert_true(webgl::get_parameter_str(ctx, webgl::GL_UNMASKED_RENDERER_WEBGL, str_out), "unmasked renderer");

        sub.assert_eq(webgl::get_parameter_i32(ctx, webgl::GL_MAX_VERTEX_ATTRIBS), 16, "MAX_VERTEX_ATTRIBS");
        sub.assert_true(webgl::get_parameter_i64(ctx, webgl::GL_MAX_ELEMENT_INDEX) > 0, "MAX_ELEMENT_INDEX i64");
        sub.assert_eq(webgl::get_parameter_i64(ctx, webgl::GL_MAX_UNIFORM_BLOCK_SIZE), 16384 as i64, "MAX_UNIFORM_BLOCK_SIZE");
        sub.assert_true(webgl::get_parameter_f32(ctx, webgl::GL_MAX_TEXTURE_LOD_BIAS) > 0.0, "MAX_TEXTURE_LOD_BIAS");

        var vp: i32[4] = [0; 4];
        sub.assert_eq(webgl::get_parameter_iv(ctx, webgl::GL_VIEWPORT, vp[..]), 4, "VIEWPORT");
        sub.assert_eq(vp[2], 16, "viewport w");
        sub.assert_eq(vp[3], 12, "viewport h");
        var pts: f32[2] = [0.0; 2];
        sub.assert_eq(webgl::get_parameter_fv(ctx, webgl::GL_ALIASED_POINT_SIZE_RANGE, pts[..]), 2, "point size range");
        sub.assert_eq(pts[0], 1.0 as f32, "point size min");

        // Texture parameters.
        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_WRAP_S, webgl::GL_CLAMP_TO_EDGE as! i32);
        webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_BASE_LEVEL, 1);
        sub.assert_eq(
            webgl::get_tex_parameter_i32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_WRAP_S),
            webgl::GL_CLAMP_TO_EDGE as! i32,
            "get_tex_parameter_i32 WRAP_S",
        );
        sub.assert_eq(
            webgl::get_tex_parameter_i32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_BASE_LEVEL),
            1,
            "get_tex_parameter_i32 BASE_LEVEL",
        );
        sub.assert_eq(
            webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_LOD),
            1000.0 as f32,
            "get_tex_parameter_f32 MAX_LOD",
        );

        // Renderbuffer & FBO attachment parameters (default FBO 0 + user FBO).
        sub.assert_eq(
            webgl::get_framebuffer_attachment_parameter(
                ctx,
                webgl::GL_FRAMEBUFFER,
                webgl::GL_BACK,
                webgl::GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE,
            ),
            webgl::GL_FRAMEBUFFER_DEFAULT as! i32,
            "default FBO BACK object type",
        );
        sub.assert_eq(
            webgl::get_framebuffer_attachment_parameter(
                ctx,
                webgl::GL_FRAMEBUFFER,
                webgl::GL_BACK,
                webgl::GL_FRAMEBUFFER_ATTACHMENT_RED_SIZE,
            ),
            8,
            "default FBO RED_SIZE",
        );
        let _ = webgl::get_framebuffer_attachment_parameter(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_BACK, 0xDEAD);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "default FBO unknown pname rejected");

        let rbo = webgl::create_renderbuffer(ctx);
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH24_STENCIL8, 32, 24);
        sub.assert_eq(webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_WIDTH), 32, "RBO width");
        sub.assert_eq(webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_HEIGHT), 24, "RBO height");
        sub.assert_eq(webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_DEPTH_SIZE), 24, "RBO depth bits");
        sub.assert_eq(webgl::get_renderbuffer_parameter(ctx, webgl::GL_RENDERBUFFER, webgl::GL_RENDERBUFFER_STENCIL_SIZE), 8, "RBO stencil bits");

        let fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_2d(ctx, webgl::GL_FRAMEBUFFER, webgl::GL_COLOR_ATTACHMENT0, webgl::GL_TEXTURE_2D, tex, 0);
        sub.assert_eq(
            webgl::get_framebuffer_attachment_parameter(
                ctx,
                webgl::GL_FRAMEBUFFER,
                webgl::GL_COLOR_ATTACHMENT0,
                webgl::GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE,
            ),
            webgl::GL_TEXTURE as! i32,
            "user FBO COLOR_ATTACHMENT0 is GL_TEXTURE",
        );
        sub.assert_eq(
            webgl::get_framebuffer_attachment_parameter(
                ctx,
                webgl::GL_FRAMEBUFFER,
                webgl::GL_COLOR_ATTACHMENT0,
                webgl::GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME,
            ),
            tex as! i32,
            "user FBO COLOR_ATTACHMENT0 handle matches",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn main() {
    var runner = lit::new_runner("goose-webgl WebGL 1.0/2.0 Pipeline & Queries Suite", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. Foundation Bugfixes & Core Guards", test_foundation_bugfixes);
    lit::run_case(runner, "2. Masks, Blend, Stencil, Raster & PixelStore", test_masks_blend_stencil_raster_and_pixel_store);
    lit::run_case(runner, "3. Introspection, Uniforms & Generic Vertex Attribs", test_shaders_uniforms_and_vertex_attribs);
    lit::run_case(runner, "4. Predicates, State/Object Getters & Extensions", test_predicates_getters_and_extensions);
    let ok = lit::finish(runner);
    assert(ok);
}
