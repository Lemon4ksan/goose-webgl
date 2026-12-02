// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Verification suite for goose-webgl: context lifecycle, GL error semantics,
// resource handle lifecycles & stale-handle rejection, fail-closed WebGlLimits,
// deterministic software clear + RGBA readback, and ANGLE probe/fallback.
//
// RUN: goose build -o %t.exe %s
// RUN: %t.exe
import std;
import webgl from "..";
import lit from "github.com/Lemon4ksan/goose-lit@v0.1.0";

fn test_context_lifecycle_and_errors(t: lit::T&) {
    t.run("Create, Resize, MakeCurrent, Destroy, and Reuse") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits {
            max_vram_bytes:      4096,
            max_viewport_width:  64,
            max_viewport_height: 64,
            ..
        };

        // Zero dims and viewport ceiling violations fail closed.
        sub.assert_true(
            webgl::webgl_create_context(ctx, 0, 16, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.InvalidArg,
            "zero width rejected",
        );
        sub.assert_true(
            webgl::webgl_create_context(ctx, 128, 16, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.LimitExceeded,
            "viewport width ceiling enforced",
        );

        let err = webgl::webgl_create_context(
            ctx,
            16,
            16,
            webgl::WebGlBackend.SoftwareNull,
            limits,
        );
        sub.assert_true(err == webgl::WebGlError.Ok, "context created");
        sub.assert_true(ctx.initialized, "initialized flag set");
        sub.assert_true(
            ctx.active_backend == webgl::WebGlActiveBackend.SoftwareNull,
            "software backend active",
        );
        sub.assert_eq(webgl::webgl_error_name(err), "Ok", "error name helper");
        sub.assert_eq(
            webgl::webgl_active_backend_name(ctx.active_backend),
            "SoftwareNull",
            "active backend name helper",
        );
        sub.assert_eq(ctx.vram_bytes, 1024 as u64, "initial framebuffer VRAM accounted");

        // Double init rejected.
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.InvalidArg,
            "double init rejected",
        );

        // Make current succeeds.
        sub.assert_true(
            webgl::webgl_make_current(ctx) == webgl::WebGlError.Ok,
            "make_current succeeds",
        );

        // Resize within limits updates dimensions and VRAM; exceeding VRAM fails closed.
        sub.assert_true(webgl::webgl_resize(ctx, 32, 32) == webgl::WebGlError.Ok, "resize 32x32 ok");
        sub.assert_eq(ctx.width, 32 as u32, "width updated");
        sub.assert_eq(ctx.height, 32 as u32, "height updated");
        sub.assert_eq(ctx.vram_bytes, 4096 as u64, "VRAM updated after resize");

        sub.assert_true(
            webgl::webgl_resize(ctx, 64, 64) == webgl::WebGlError.OutOfMemory,
            "resize exceeding max_vram_bytes rejected",
        );
        sub.assert_eq(ctx.width, 32 as u32, "width unchanged on failed resize");

        webgl::webgl_destroy_context(ctx);
        sub.assert_false(ctx.initialized, "context reset after destroy");
        sub.assert_eq(ctx.vram_bytes, 0 as u64, "VRAM zero after destroy");

        // Reuse destroyed context cleanly.
        let err2 = webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits);
        sub.assert_true(err2 == webgl::WebGlError.Ok, "context re-created after destroy");
        webgl::webgl_destroy_context(ctx);
    };

    t.run("Sticky GL Error Semantics") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "initially GL_NO_ERROR");

        // Trigger INVALID_ENUM first, then INVALID_VALUE; first error must stick.
        webgl::enable(ctx, 0xDEAD);
        webgl::viewport(ctx, 0, 0, -4, 8);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "first sticky error returned");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "error cleared after get_error");

        // Invalid clear mask triggers INVALID_VALUE.
        webgl::clear(ctx, 0x12345678);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "invalid clear mask");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_buffers_vaos_and_stale_handles(t: lit::T&) {
    t.run("Buffer Lifecycle, Bounds Checks, and Stale Handle Rejection") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );
        let base_vram = ctx.vram_bytes;

        let buf = webgl::create_buffer(ctx);
        sub.assert_true(buf != webgl::WEBGL_HANDLE_NONE, "buffer handle non-zero");
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, buf);

        var bytes: u8[16] = [1; 16];
        webgl::buffer_data(ctx, webgl::GL_ARRAY_BUFFER, bytes[..], webgl::GL_STATIC_DRAW);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "buffer_data ok");
        sub.assert_eq(ctx.vram_bytes, base_vram + 16, "buffer VRAM tracked");

        var patch: u8[4] = [9; 4];
        webgl::buffer_sub_data(ctx, webgl::GL_ARRAY_BUFFER, 12, patch[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "in-bounds buffer_sub_data ok");

        webgl::buffer_sub_data(ctx, webgl::GL_ARRAY_BUFFER, 14, patch[..]);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "out-of-bounds buffer_sub_data rejected",
        );

        webgl::delete_buffer(ctx, buf);
        sub.assert_eq(ctx.vram_bytes, base_vram, "VRAM refunded on delete_buffer");
        sub.assert_eq(ctx.bound_array_buffer, 0 as u32, "deleted buffer unbound");

        // Stale handle rejected even after slot reuse.
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, buf);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "binding deleted buffer rejected",
        );

        let buf2 = webgl::create_buffer(ctx);
        sub.assert_true(buf2 != buf, "reused slot gets bumped generation handle");
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, buf);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "old handle still rejected after slot reuse",
        );
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, buf2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "new handle binds cleanly");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("VAO Lifecycle and Vertex Attrib Validation") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vao = webgl::create_vertex_array(ctx);
        sub.assert_true(vao != 0, "vao created");
        webgl::bind_vertex_array(ctx, vao);
        webgl::enable_vertex_attrib_array(ctx, 0);

        // Per WebGL spec, vertex_attrib_pointer without ARRAY_BUFFER succeeds only when offset == 0.
        webgl::vertex_attrib_pointer(ctx, 0, 3, webgl::GL_FLOAT, false, 12, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_NO_ERROR,
            "attrib pointer without VBO and offset == 0 ok",
        );
        webgl::vertex_attrib_pointer(ctx, 0, 3, webgl::GL_FLOAT, false, 12, 4);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "attrib pointer without VBO and non-zero offset fails",
        );

        let vbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, vbo);
        webgl::vertex_attrib_pointer(ctx, 0, 3, webgl::GL_FLOAT, false, 12, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "attrib pointer with VBO ok");
        webgl::disable_vertex_attrib_array(ctx, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "disable attrib array ok");

        webgl::delete_vertex_array(ctx, vao);
        webgl::bind_vertex_array(ctx, vao);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "stale VAO handle rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_shaders_programs_and_draw_guards(t: lit::T&) {
    t.run("Shader Compile, Program Link, Uniforms, and Draw Validation") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits {
            max_shader_source_bytes: 512,
            max_draw_count:          64,
            ..
        };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 16, 16, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let vs = webgl::create_shader(ctx, webgl::GL_VERTEX_SHADER);
        let fs = webgl::create_shader(ctx, webgl::GL_FRAGMENT_SHADER);
        sub.assert_true(vs != 0 && fs != 0, "shaders created");

        // Bad shader without main fails compilation with info log.
        webgl::shader_source(ctx, vs, "attribute vec3 a_pos;");
        sub.assert_false(webgl::compile_shader(ctx, vs), "shader without main fails compile");
        var log_buf: u8[>..] = [];
        sub.assert_true(webgl::get_shader_info_log(ctx, vs, log_buf), "shader info log fetched");
        sub.assert_true(log_buf.len > 0, "shader info log non-empty on compile error");

        // Valid VS and FS compile and link.
        let vs_src = "attribute vec3 a_pos; uniform mat4 u_mvp; void main() { gl_Position = u_mvp * vec4(a_pos, 1.0); }";
        let fs_src = "precision mediump float; uniform vec4 u_color; void main() { gl_FragColor = u_color; }";
        webgl::shader_source(ctx, vs, vs_src);
        webgl::shader_source(ctx, fs, fs_src);
        sub.assert_true(webgl::compile_shader(ctx, vs), "VS compiles");
        sub.assert_true(webgl::compile_shader(ctx, fs), "FS compiles");

        let prog = webgl::create_program(ctx);
        // Linking before attaching both shaders fails with an info log.
        sub.assert_false(webgl::link_program(ctx, prog), "empty program fails link");
        var prog_log: u8[>..] = [];
        sub.assert_true(
            webgl::get_program_info_log(ctx, prog, prog_log),
            "program info log fetched",
        );
        sub.assert_true(prog_log.len > 0, "program info log non-empty on link error");

        webgl::attach_shader(ctx, prog, vs);
        webgl::attach_shader(ctx, prog, fs);
        sub.assert_true(webgl::link_program(ctx, prog), "program links");
        webgl::use_program(ctx, prog);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "use_program ok");

        let pos_loc = webgl::get_attrib_location(ctx, prog, "a_pos");
        let miss_attr = webgl::get_attrib_location(ctx, prog, "a_missing");
        let mvp_loc = webgl::get_uniform_location(ctx, prog, "u_mvp");
        let col_loc = webgl::get_uniform_location(ctx, prog, "u_color");
        let miss_uni = webgl::get_uniform_location(ctx, prog, "u_missing");
        sub.assert_true(pos_loc >= 0, "a_pos found");
        sub.assert_eq(miss_attr, -1 as i32, "a_missing returns -1");
        sub.assert_true(mvp_loc >= 0, "u_mvp found");
        sub.assert_true(col_loc >= 0, "u_color found");
        sub.assert_eq(miss_uni, -1 as i32, "u_missing returns -1");

        webgl::uniform1i(ctx, col_loc, 0);
        webgl::uniform1f(ctx, col_loc, 1.0);
        webgl::uniform2f(ctx, col_loc, 1.0, 2.0);
        webgl::uniform3f(ctx, col_loc, 1.0, 2.0, 3.0);
        webgl::uniform4f(ctx, col_loc, 1.0, 0.5, 0.25, 1.0);
        var mat: f32[16] = [
            1.0, 0.0, 0.0, 0.0,
            0.0, 1.0, 0.0, 0.0,
            0.0, 0.0, 1.0, 0.0,
            0.0, 0.0, 0.0, 1.0,
        ];
        webgl::uniform_matrix4fv(ctx, mvp_loc, false, mat[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "uniform uploads ok");

        var bad_mat: f32[12] = [0.0; 12];
        webgl::uniform_matrix4fv(ctx, mvp_loc, false, bad_mat[..]);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "non-16 float matrix slice rejected",
        );

        // Draw arrays valid + max_draw_count ceiling.
        webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 6);
        webgl::draw_arrays_instanced(ctx, webgl::GL_TRIANGLES, 0, 6, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "draw_arrays & instanced ok");

        webgl::draw_arrays(ctx, webgl::GL_TRIANGLES, 0, 128);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "draw count above max_draw_count rejected",
        );

        // Draw elements bounds check against EBO.
        let ebo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, ebo);
        var idx_bytes: u8[12] = [0; 12]; // 6 u16 indices
        webgl::buffer_data(ctx, webgl::GL_ELEMENT_ARRAY_BUFFER, idx_bytes[..], webgl::GL_STATIC_DRAW);
        webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 6, webgl::GL_UNSIGNED_SHORT, 0);
        webgl::draw_elements_instanced(ctx, webgl::GL_TRIANGLES, 6, webgl::GL_UNSIGNED_SHORT, 0, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "in-bounds draw_elements ok");

        webgl::draw_elements(ctx, webgl::GL_TRIANGLES, 7, webgl::GL_UNSIGNED_SHORT, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "out-of-bounds draw_elements rejected",
        );

        // Deferred shader & program deletion and stale handle rejection.
        webgl::delete_shader(ctx, vs);
        webgl::delete_program(ctx, prog);
        // Program is still current (delete_pending == true), so re-using it is INVALID_OPERATION.
        webgl::use_program(ctx, prog);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "delete-pending program rejected in use_program",
        );
        // Unbinding finalizes prog and its delete-pending attached shader vs.
        webgl::use_program(ctx, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "unbind program finalizes deleted objects");
        webgl::use_program(ctx, prog);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "deleted same-context program rejected with INVALID_VALUE",
        );
        webgl::shader_source(ctx, vs, vs_src);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_VALUE,
            "deleted same-context shader rejected with INVALID_VALUE",
        );
        webgl::use_program(ctx, webgl::WEBGL_FOREIGN_HANDLE);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "foreign program handle rejected with INVALID_OPERATION",
        );
        webgl::shader_source(ctx, webgl::WEBGL_FOREIGN_HANDLE, vs_src);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "foreign shader handle rejected with INVALID_OPERATION",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_textures_fbos_rbos_and_limits(t: lit::T&) {
    t.run("Texture, FBO, and RBO Lifecycles + Stale Handle Rejection") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 16, 16, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create context",
        );

        let tex = webgl::create_texture(ctx);
        webgl::active_texture(ctx, webgl::GL_TEXTURE0);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);

        var px: u8[16] = [255; 16]; // 2x2 RGBA8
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
            px[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_image_2d ok");

        // Short slice rejected.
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
            px[..],
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "undersized pixel slice rejected",
        );

        var sub_px: u8[4] = [10, 20, 30, 40];
        webgl::tex_sub_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            1,
            1,
            1,
            1,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            sub_px[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_sub_image_2d ok");

        webgl::tex_parameteri(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_FILTER, webgl::GL_LINEAR as! i32);
        webgl::generate_mipmap(ctx, webgl::GL_TEXTURE_2D);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_parameteri & mipmap ok");

        // FBO incomplete until color attachment bound, then complete.
        let fbo = webgl::create_framebuffer(ctx);
        let rbo = webgl::create_renderbuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        sub.assert_eq(
            webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
            webgl::GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT,
            "empty FBO incomplete",
        );

        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            tex,
            0,
        );
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        webgl::renderbuffer_storage(ctx, webgl::GL_RENDERBUFFER, webgl::GL_DEPTH_COMPONENT16, 2, 2);
        webgl::framebuffer_renderbuffer(
            ctx,
            webgl::GL_FRAMEBUFFER,
            webgl::GL_DEPTH_ATTACHMENT,
            webgl::GL_RENDERBUFFER,
            rbo,
        );
        sub.assert_eq(
            webgl::check_framebuffer_status(ctx, webgl::GL_FRAMEBUFFER),
            webgl::GL_FRAMEBUFFER_COMPLETE,
            "attached FBO complete",
        );

        // Delete & reject stale texture, FBO, RBO handles.
        webgl::delete_texture(ctx, tex);
        webgl::delete_framebuffer(ctx, fbo);
        webgl::delete_renderbuffer(ctx, rbo);

        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "stale texture rejected");
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "stale FBO rejected");
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "stale RBO rejected");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("Fail-Closed WebGlLimits Count and VRAM Ceilings") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits {
            max_buffers:    2,
            max_textures:   1,
            max_shaders:    1,
            max_programs:   1,
            max_vaos:       1,
            max_fbos:       1,
            max_rbos:       1,
            max_samplers:   1,
            max_vram_bytes: 512,
            ..
        };
        // 8x8 RGBA framebuffer = 256 B; remaining VRAM headroom = 256 B.
        sub.assert_true(
            webgl::webgl_create_context(ctx, 8, 8, webgl::WebGlBackend.SoftwareNull, limits) ==
                webgl::WebGlError.Ok,
            "create context under tight limits",
        );

        let b1 = webgl::create_buffer(ctx);
        let b2 = webgl::create_buffer(ctx);
        let b3 = webgl::create_buffer(ctx);
        sub.assert_true(b1 != 0 && b2 != 0, "two buffers allowed");
        sub.assert_eq(b3, 0 as u32, "third buffer blocked by max_buffers");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "buffer ceiling OOM");

        let t1 = webgl::create_texture(ctx);
        let t2 = webgl::create_texture(ctx);
        sub.assert_true(t1 != 0 && t2 == 0, "max_textures enforced");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "texture ceiling OOM");

        let s1 = webgl::create_sampler(ctx);
        let s2 = webgl::create_sampler(ctx);
        sub.assert_true(s1 != 0 && s2 == 0, "max_samplers enforced");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "sampler ceiling OOM");
        webgl::bind_sampler(ctx, 0, s1);
        webgl::delete_sampler(ctx, s1);
        webgl::bind_sampler(ctx, 0, s1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "stale sampler rejected");

        // VRAM ceiling: 200 B fits (256+200=456 <= 512), additional 100 B fails (> 512).
        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, b1);
        webgl::buffer_data_alloc(ctx, webgl::GL_ARRAY_BUFFER, 200, webgl::GL_STATIC_DRAW);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "200 B buffer fits in VRAM");

        webgl::bind_buffer(ctx, webgl::GL_ARRAY_BUFFER, b2);
        webgl::buffer_data_alloc(ctx, webgl::GL_ARRAY_BUFFER, 100, webgl::GL_STATIC_DRAW);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "VRAM ceiling enforced");
        sub.assert_eq(ctx.vram_bytes, 456 as u64, "VRAM accounting unchanged on OOM");

        // Free b1 -> b2 can now allocate 100 B and a new buffer slot is available.
        webgl::delete_buffer(ctx, b1);
        webgl::buffer_data_alloc(ctx, webgl::GL_ARRAY_BUFFER, 100, webgl::GL_STATIC_DRAW);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "VRAM reclaimed after delete");
        let b4 = webgl::create_buffer(ctx);
        sub.assert_true(b4 != 0, "buffer slot reclaimed after delete");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_clear_readback_and_angle_probe(t: lit::T&) {
    t.run("Deterministic Software Clear, Scissor, and RGBA Readback") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(
            webgl::webgl_create_context(ctx, 4, 4, webgl::WebGlBackend.SoftwareNull) ==
                webgl::WebGlError.Ok,
            "create 4x4 software context",
        );

        webgl::enable(ctx, webgl::GL_BLEND);
        webgl::blend_func(ctx, webgl::GL_SRC_ALPHA, webgl::GL_ONE_MINUS_SRC_ALPHA);
        webgl::enable(ctx, webgl::GL_DEPTH_TEST);
        webgl::depth_func(ctx, webgl::GL_LEQUAL);
        webgl::enable(ctx, webgl::GL_CULL_FACE);
        webgl::cull_face(ctx, webgl::GL_BACK);
        webgl::front_face(ctx, webgl::GL_CCW);
        webgl::clear_depth(ctx, 1.0);
        webgl::clear_stencil(ctx, 0);
        webgl::clear_color(ctx, 1.0, 0.5, 0.25, 1.0);
        webgl::clear(
            ctx,
            webgl::GL_COLOR_BUFFER_BIT | webgl::GL_DEPTH_BUFFER_BIT | webgl::GL_STENCIL_BUFFER_BIT,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "pipeline state & clear ok");

        var fb: u8[64] = [0; 64];
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 4, 4, fb[..]), "full readback ok");
        sub.assert_eq(fb[0], 255 as u8, "pixel (0,0) R=255");
        sub.assert_eq(fb[1], 128 as u8, "pixel (0,0) G=128");
        sub.assert_eq(fb[2], 64 as u8, "pixel (0,0) B=64");
        sub.assert_eq(fb[3], 255 as u8, "pixel (0,0) A=255");
        sub.assert_eq(fb[60], 255 as u8, "pixel (3,3) R=255");
        sub.assert_eq(fb[61], 128 as u8, "pixel (3,3) G=128");
        sub.assert_eq(fb[62], 64 as u8, "pixel (3,3) B=64");
        sub.assert_eq(fb[63], 255 as u8, "pixel (3,3) A=255");

        // Scissor-clipped clear updates only inner 2x2 rect.
        webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
        webgl::scissor(ctx, 1, 1, 2, 2);
        webgl::clear_color(ctx, 0.0, 1.0, 0.0, 0.5);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
        webgl::disable(ctx, webgl::GL_SCISSOR_TEST);

        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 4, 4, fb[..]), "post-scissor readback");
        // Corner (0,0) preserved.
        sub.assert_eq(fb[0], 255 as u8, "corner R preserved");
        sub.assert_eq(fb[1], 128 as u8, "corner G preserved");
        // Inner pixel (1,1) at offset (1*4 + 1)*4 = 20 updated.
        sub.assert_eq(fb[20], 0 as u8, "scissor inner R=0");
        sub.assert_eq(fb[21], 255 as u8, "scissor inner G=255");
        sub.assert_eq(fb[22], 0 as u8, "scissor inner B=0");
        sub.assert_eq(fb[23], 128 as u8, "scissor inner A=128");

        // Sub-rect readback and bounds rejection.
        var sub_fb: u8[16] = [0; 16];
        sub.assert_true(
            webgl::webgl_read_pixels_rgba(ctx, 1, 1, 2, 2, sub_fb[..]),
            "2x2 sub-rect readback ok",
        );
        sub.assert_eq(sub_fb[1], 255 as u8, "sub-rect pixel (0,0) G=255");
        sub.assert_eq(sub_fb[13], 255 as u8, "sub-rect pixel (1,1) G=255");

        var tiny: u8[4] = [0; 4];
        sub.assert_false(
            webgl::webgl_read_pixels_rgba(ctx, 0, 0, 2, 2, tiny[..]),
            "undersized dst slice rejected",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "undersized dst error");
        sub.assert_false(
            webgl::webgl_read_pixels_rgba(ctx, 3, 3, 2, 2, sub_fb[..]),
            "out-of-bounds rect rejected",
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "oob rect error");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("ANGLE Dynamic Probe and Graceful AutoAngle Fallback") { sub: lit::T& =>
        // Probe must never crash whether ANGLE is installed or not.
        let _ = webgl::webgl_probe_angle();
        let missing_probe = webgl::webgl_probe_angle("/nonexistent/goose_webgl_angle_dir");
        sub.assert_false(missing_probe, "probe returns false for missing dir");

        // AutoAngle gracefully creates either ANGLE or SoftwareNull context.
        var ctx = webgl::WebGlContext { .. };
        let err = webgl::webgl_create_context(
            ctx,
            4,
            4,
            webgl::WebGlBackend.AutoAngle,
            webgl::WebGlLimits { .. },
            "/nonexistent/goose_webgl_angle_dir",
        );
        sub.assert_true(err == webgl::WebGlError.Ok, "AutoAngle context succeeds");
        sub.assert_true(
            ctx.active_backend != webgl::WebGlActiveBackend.None,
            "active backend resolved",
        );

        webgl::clear_color(ctx, 0.0, 0.0, 1.0, 1.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
        var px: u8[64] = [0; 64];
        sub.assert_true(webgl::webgl_read_pixels_rgba(ctx, 0, 0, 4, 4, px[..]), "AutoAngle readback");
        sub.assert_eq(px[0], 0 as u8, "AutoAngle clear R=0");
        sub.assert_eq(px[2], 255 as u8, "AutoAngle clear B=255");
        sub.assert_eq(px[3], 255 as u8, "AutoAngle clear A=255");

        webgl::webgl_destroy_context(ctx);
    };
}

fn main() {
    var runner = lit::new_runner("goose-webgl Verification Suite", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. Context Lifecycle & Sticky GL Errors", test_context_lifecycle_and_errors);
    lit::run_case(runner, "2. Buffers, VAOs & Stale Handle Rejection", test_buffers_vaos_and_stale_handles);
    lit::run_case(runner, "3. Shaders, Programs & Draw Bounds", test_shaders_programs_and_draw_guards);
    lit::run_case(runner, "4. Textures, FBOs, RBOs & WebGlLimits", test_textures_fbos_rbos_and_limits);
    lit::run_case(runner, "5. Software Clear, RGBA Readback & ANGLE Probe", test_clear_readback_and_angle_probe);
    let ok = lit::finish(runner);
    assert(ok);
}
