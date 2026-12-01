// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Verification suite for WebGL 1.0/2.0 textures (parameterf, copy, compressed,
// immutable storage, 3D/2D_ARRAY, PBO uploads), samplers, MSAA RBOs,
// internalformat queries, layered FBO attachments, blit, MRT draw/read buffers,
// clearBuffer*, invalidateFramebuffer*, and general/PBO readPixels.
//
// RUN: goose build -o %t.exe %s
// RUN: %t.exe
import std;
import webgl from "..";
import lit from "github.com/Lemon4ksan/goose-lit@v0.1.0";

fn make_sw_ctx(
    ctx:    webgl::WebGlContext&,
    w:      u32,
    h:      u32,
    limits: webgl::WebGlLimits = webgl::WebGlLimits { .. },
) -> bool {
    return webgl::webgl_create_context(ctx, w, h, webgl::WebGlBackend.SoftwareNull, limits) ==
        webgl::WebGlError.Ok;
}

fn fill_rgba_solid(buf: u8[:], r: u8, g: u8, b: u8, a: u8) {
    let n = buf.len / 4;
    for i in n {
        let p = i * 4;
        buf[p + 0] = r;
        buf[p + 1] = g;
        buf[p + 2] = b;
        buf[p + 3] = a;
    }
}

fn test_tex_paramf_and_copy(t: lit::T&) {
    t.run("tex_parameterf State & Validation") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 8, 8), "create ctx");

        // Unbound texture rejected.
        webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_LOD, -2.5);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "unbound tex rejected");

        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_LOD, -2.5);
        webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_LOD, 6.25);
        webgl::tex_parameterf(
            ctx,
            webgl::GL_TEXTURE_2D,
            webgl::GL_TEXTURE_MAG_FILTER,
            webgl::GL_NEAREST as f32,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "valid tex_parameterf");
        sub.assert_eq(
            webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MIN_LOD),
            -2.5 as f32,
            "MIN_LOD readback",
        );
        sub.assert_eq(
            webgl::get_tex_parameter_f32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAX_LOD),
            6.25 as f32,
            "MAX_LOD readback",
        );
        sub.assert_eq(
            webgl::get_tex_parameter_i32(ctx, webgl::GL_TEXTURE_2D, webgl::GL_TEXTURE_MAG_FILTER),
            webgl::GL_NEAREST as! i32,
            "MAG_FILTER updated via tex_parameterf",
        );

        webgl::tex_parameterf(ctx, 0xDEAD, webgl::GL_TEXTURE_MIN_LOD, 0.0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad target");
        webgl::tex_parameterf(ctx, webgl::GL_TEXTURE_2D, 0xDEAD, 0.0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad pname");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("copy_tex_image_2d, copy_tex_sub_image_2d & copy_tex_sub_image_3d") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 8, 8), "create ctx");

        // Clear default FB to (200, 40, 120, 255).
        webgl::clear_color(ctx, 200.0 / 255.0, 40.0 / 255.0, 120.0 / 255.0, 1.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);

        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);
        let base_vram = ctx.vram_bytes;
        webgl::copy_tex_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, webgl::GL_RGBA, 0, 0, 4, 4, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "copy_tex_image_2d ok");
        sub.assert_eq(ctx.vram_bytes, base_vram + 64, "copy_tex_image_2d VRAM accounted");

        // Invalid border and format rejected.
        webgl::copy_tex_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, webgl::GL_RGBA, 0, 0, 4, 4, 1);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "non-zero border rejected");
        webgl::copy_tex_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, 0xDEAD, 0, 0, 4, 4, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad format rejected");

        // Clear default FB to green and copy 2x2 into (2,2) of tex.
        webgl::clear_color(ctx, 0.0, 1.0, 0.0, 1.0);
        webgl::clear(ctx, webgl::GL_COLOR_BUFFER_BIT);
        webgl::copy_tex_sub_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, 2, 2, 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "copy_tex_sub_image_2d ok");
        webgl::copy_tex_sub_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, 3, 3, 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "OOB copy_tex_sub_image_2d");

        // Verify copied pixels by attaching tex to an FBO and reading back.
        let fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            tex,
            0,
        );
        var px: u8[64] = [0; 64];
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read back copied 2D tex");
        sub.assert_eq(px[0], 200 as u8, "(0,0) R preserved");
        sub.assert_eq(px[1], 40 as u8, "(0,0) G preserved");
        sub.assert_eq(px[2], 120 as u8, "(0,0) B preserved");
        let p22 = (2 * 4 + 2) * 4;
        sub.assert_eq(px[p22 + 0], 0 as u8, "(2,2) R overwritten");
        sub.assert_eq(px[p22 + 1], 255 as u8, "(2,2) G overwritten");
        sub.assert_eq(px[p22 + 3], 255 as u8, "(2,2) A overwritten");

        // Switch read FB back to default FB for copy_tex_sub_image_3d.
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, 0);
        let tex3 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D_ARRAY, tex3);
        let empty: const u8[:] = "";
        webgl::tex_image_3d(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            2,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            empty,
        );
        webgl::copy_tex_sub_image_3d(ctx, webgl::GL_TEXTURE_2D_ARRAY, 0, 1, 1, 0, 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "copy_tex_sub_image_3d ok");
        webgl::copy_tex_sub_image_3d(ctx, webgl::GL_TEXTURE_2D_ARRAY, 0, 0, 0, 2, 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "OOB zoffset rejected");

        // Attach layer 0 to read FBO and verify pixels copied into (1,1).
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_layer(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            tex3,
            0,
            0,
        );
        var px3: u8[64] = [0; 64];
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px3[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read back 2D_ARRAY layer 0");
        sub.assert_eq(px3[1], 0 as u8, "(0,0) untouched 0");
        let p11 = (1 * 4 + 1) * 4;
        sub.assert_eq(px3[p11 + 1], 255 as u8, "(1,1) copied G=255");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_compressed_storage_and_3d(t: lit::T&) {
    t.run("Compressed 2D & 3D Textures") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 8, 8), "create ctx");

        let tex2 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex2);
        var etc_rgb:  u8[8]  = [0xAA; 8];
        var etc_rgba: u8[16] = [0x55; 16];
        let v0 = ctx.vram_bytes;
        webgl::compressed_tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_COMPRESSED_RGB8_ETC2,
            4,
            4,
            0,
            etc_rgb[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed 2D ETC2 RGB8 ok");
        sub.assert_eq(ctx.vram_bytes, v0 + 8, "compressed 2D VRAM +8");

        webgl::compressed_tex_sub_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            0,
            0,
            4,
            4,
            webgl::GL_COMPRESSED_RGB8_ETC2,
            etc_rgb[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed sub 2D ok");

        // Wrong byte size & unknown format rejected.
        webgl::compressed_tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            4,
            4,
            0,
            etc_rgb[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "wrong compressed size");
        webgl::compressed_tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            etc_rgba[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "uncompressed format rejected");

        // 3D compressed upload & sub-upload.
        let tex3 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D_ARRAY, tex3);
        var etc3d: u8[32] = [0xCC; 32];
        let v1 = ctx.vram_bytes;
        webgl::compressed_tex_image_3d(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            4,
            4,
            2,
            0,
            etc3d[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed 3D ok");
        sub.assert_eq(ctx.vram_bytes, v1 + 32, "compressed 3D VRAM +32");

        webgl::compressed_tex_sub_image_3d(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            0,
            0,
            1,
            4,
            4,
            1,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            etc_rgba[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed sub 3D ok");
        webgl::compressed_tex_sub_image_3d(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            0,
            0,
            2,
            4,
            4,
            1,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            etc_rgba[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "compressed sub 3D OOB");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("tex_storage_2d & tex_storage_3d Immutability and Mip-Pyramid VRAM") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits {
            max_vram_bytes:      1024,
            max_viewport_width:  64,
            max_viewport_height: 64,
            ..
        };
        sub.assert_true(make_sw_ctx(ctx, 4, 4, limits), "create ctx (64B default FB)");

        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex);

        // Unsized format and too many mip levels rejected.
        webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 1, webgl::GL_RGBA, 8, 8);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "unsized format rejected");
        webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 5, webgl::GL_RGBA8, 8, 8);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "excess mip levels rejected");

        // 8x8 RGBA8 with 4 levels: (64 + 16 + 4 + 1) * 4 = 340 bytes.
        let v0 = ctx.vram_bytes;
        webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 4, webgl::GL_RGBA8, 8, 8);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_storage_2d 8x8x4 ok");
        sub.assert_eq(ctx.vram_bytes, v0 + 340, "full 2D mip pyramid VRAM = 340B");

        // Immutability enforced on all reallocation entry points.
        webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_2D, 1, webgl::GL_RGBA8, 4, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double tex_storage_2d");
        let empty: const u8[:] = "";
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
            empty,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "tex_image_2d on immutable");
        webgl::copy_tex_image_2d(ctx, webgl::GL_TEXTURE_2D, 0, webgl::GL_RGBA, 0, 0, 4, 4, 0);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "copy_tex_image_2d on immutable",
        );

        // 3D storage: 4x4x4 RGBA8 with 3 levels: (64 + 8 + 1) * 4 = 292 bytes.
        let tex3 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, tex3);
        let v1 = ctx.vram_bytes;
        webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 3, webgl::GL_RGBA8, 4, 4, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_storage_3d 4x4x4x3 ok");
        sub.assert_eq(ctx.vram_bytes, v1 + 292, "full 3D mip pyramid VRAM = 292B");

        webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_3D, 1, webgl::GL_RGBA8, 2, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "double tex_storage_3d");

        // 2D_ARRAY storage exceeding remaining VRAM (1024 - 64 - 340 - 292 = 328B) fails closed.
        let tex_arr = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D_ARRAY, tex_arr);
        webgl::tex_storage_3d(ctx, webgl::GL_TEXTURE_2D_ARRAY, 1, webgl::GL_RGBA8, 8, 8, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "storage VRAM ceiling enforced");

        // Non-square cubemap storage rejected.
        let cube = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_CUBE_MAP, cube);
        webgl::tex_storage_2d(ctx, webgl::GL_TEXTURE_CUBE_MAP, 1, webgl::GL_RGBA8, 4, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "non-square cubemap rejected");

        // Deleting textures reclaims all pyramid VRAM.
        webgl::delete_texture(ctx, tex);
        webgl::delete_texture(ctx, tex3);
        sub.assert_eq(ctx.vram_bytes, 64 as u64, "pyramid VRAM fully reclaimed");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("tex_image_3d & tex_sub_image_3d Pixel Upload and Readback") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        let tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, tex);
        var vol: u8[128] = [0; 128];
        fill_rgba_solid(vol[..], 10, 20, 30, 255);
        webgl::tex_image_3d(
            ctx,
            webgl::GL_TEXTURE_3D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            2,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            vol[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_image_3d ok");

        var patch: u8[16] = [0; 16];
        fill_rgba_solid(patch[..], 240, 120, 60, 255);
        webgl::tex_sub_image_3d(
            ctx,
            webgl::GL_TEXTURE_3D,
            0,
            1,
            2,
            0,
            2,
            2,
            1,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            patch[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_sub_image_3d ok");

        // Undersized slice and OOB sub-volume rejected.
        var tiny: u8[4] = [0; 4];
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
            tiny[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "undersized 3D slice");
        webgl::tex_sub_image_3d(
            ctx,
            webgl::GL_TEXTURE_3D,
            0,
            3,
            0,
            0,
            2,
            2,
            1,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            patch[..],
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "OOB 3D sub-rect");

        let fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_layer(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            tex,
            0,
            0,
        );
        var out: u8[64] = [0; 64];
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, out[..]);
        sub.assert_eq(out[0], 10 as u8, "(0,0) base R=10");
        let p12 = (2 * 4 + 1) * 4;
        sub.assert_eq(out[p12 + 0], 240 as u8, "(1,2) sub R=240");
        sub.assert_eq(out[p12 + 1], 120 as u8, "(1,2) sub G=120");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_pbo_texture_uploads(t: lit::T&) {
    t.run("All 8 PBO-Offset Texture Upload Variants & Bounds Guards") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        let tex2 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, tex2);
        // Without bound PIXEL_UNPACK_BUFFER, PBO upload must fail.
        webgl::tex_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            2,
            2,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            0,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "no unpack PBO rejected");

        // Upload 160 bytes into PIXEL_UNPACK_BUFFER:
        // [0..16): (11,22,33,255), [16..80): (77,88,99,255), [80..160): (210,190,170,255)
        let pbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_PIXEL_UNPACK_BUFFER, pbo);
        var raw: u8[160] = [0; 160];
        fill_rgba_solid(raw[0..16], 11, 22, 33, 255);
        fill_rgba_solid(raw[16..80], 77, 88, 99, 255);
        fill_rgba_solid(raw[80..160], 210, 190, 170, 255);
        webgl::buffer_data(ctx, webgl::GL_PIXEL_UNPACK_BUFFER, raw[..], webgl::GL_STATIC_DRAW);

        // 1 & 2: tex_image_2d_pbo + tex_sub_image_2d_pbo
        webgl::tex_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            16,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_image_2d_pbo ok");
        webgl::tex_sub_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            1,
            1,
            2,
            2,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            0,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_sub_image_2d_pbo ok");

        // OOB PBO offset rejected.
        webgl::tex_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            128,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "OOB 2D PBO rejected");

        // Verify pixels actually came from PBO.
        let fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            tex2,
            0,
        );
        var px: u8[64] = [0; 64];
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
        sub.assert_eq(px[0], 77 as u8, "2D PBO base R=77");
        let p11 = (1 * 4 + 1) * 4;
        sub.assert_eq(px[p11 + 0], 11 as u8, "2D sub PBO R=11");
        sub.assert_eq(px[p11 + 1], 22 as u8, "2D sub PBO G=22");

        // 3 & 4: tex_image_3d_pbo + tex_sub_image_3d_pbo
        let tex3 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_3D, tex3);
        webgl::tex_image_3d_pbo(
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
            80,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_image_3d_pbo ok");
        webgl::tex_sub_image_3d_pbo(
            ctx,
            webgl::GL_TEXTURE_3D,
            0,
            0,
            0,
            0,
            1,
            1,
            1,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            0,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "tex_sub_image_3d_pbo ok");
        webgl::tex_sub_image_3d_pbo(
            ctx,
            webgl::GL_TEXTURE_3D,
            0,
            0,
            0,
            0,
            2,
            2,
            2,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            144,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "OOB 3D sub PBO rejected");

        webgl::framebuffer_texture_layer(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            tex3,
            0,
            0,
        );
        var px3: u8[16] = [0; 16];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px3[..]);
        sub.assert_eq(px3[0], 11 as u8, "3D sub PBO (0,0) R=11");
        sub.assert_eq(px3[4], 210 as u8, "3D base PBO (1,0) R=210");

        // 5 & 6: compressed_tex_image_2d_pbo + compressed_tex_sub_image_2d_pbo
        let ctex2 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, ctex2);
        webgl::compressed_tex_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            4,
            4,
            0,
            16,
            16,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed_tex_image_2d_pbo ok");
        webgl::compressed_tex_sub_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            0,
            0,
            4,
            4,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            16,
            32,
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_NO_ERROR,
            "compressed_tex_sub_image_2d_pbo ok",
        );
        webgl::compressed_tex_image_2d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            4,
            4,
            0,
            16,
            152,
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "OOB compressed 2D PBO rejected",
        );

        // 7 & 8: compressed_tex_image_3d_pbo + compressed_tex_sub_image_3d_pbo
        let ctex3 = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D_ARRAY, ctex3);
        webgl::compressed_tex_image_3d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            4,
            4,
            2,
            0,
            32,
            16,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "compressed_tex_image_3d_pbo ok");
        webgl::compressed_tex_sub_image_3d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            0,
            0,
            1,
            4,
            4,
            1,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            16,
            64,
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_NO_ERROR,
            "compressed_tex_sub_image_3d_pbo ok",
        );
        webgl::compressed_tex_sub_image_3d_pbo(
            ctx,
            webgl::GL_TEXTURE_2D_ARRAY,
            0,
            0,
            0,
            0,
            4,
            4,
            1,
            webgl::GL_COMPRESSED_RGBA8_ETC2_EAC,
            16,
            152,
        );
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "OOB compressed 3D sub PBO rejected",
        );

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_samplers_complete(t: lit::T&) {
    t.run("is_sampler, sampler_parameteri/f & get_sampler_parameter_i32/f32") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        sub.assert_false(webgl::is_sampler(ctx, 0), "0 is not a sampler");
        let s = webgl::create_sampler(ctx);
        sub.assert_true(webgl::is_sampler(ctx, s), "live handle is_sampler");

        webgl::sampler_parameteri(
            ctx,
            s,
            webgl::GL_TEXTURE_MIN_FILTER,
            webgl::GL_LINEAR_MIPMAP_LINEAR as! i32,
        );
        webgl::sampler_parameteri(ctx, s, webgl::GL_TEXTURE_MAG_FILTER, webgl::GL_NEAREST as! i32);
        webgl::sampler_parameteri(ctx, s, webgl::GL_TEXTURE_WRAP_S, webgl::GL_CLAMP_TO_EDGE as! i32);
        webgl::sampler_parameteri(ctx, s, webgl::GL_TEXTURE_WRAP_T, webgl::GL_MIRRORED_REPEAT as! i32);
        webgl::sampler_parameteri(ctx, s, webgl::GL_TEXTURE_WRAP_R, webgl::GL_CLAMP_TO_EDGE as! i32);
        webgl::sampler_parameteri(
            ctx,
            s,
            webgl::GL_TEXTURE_COMPARE_MODE,
            webgl::GL_COMPARE_REF_TO_TEXTURE as! i32,
        );
        webgl::sampler_parameteri(ctx, s, webgl::GL_TEXTURE_COMPARE_FUNC, webgl::GL_GREATER as! i32);
        webgl::sampler_parameterf(ctx, s, webgl::GL_TEXTURE_MIN_LOD, -3.5);
        webgl::sampler_parameterf(ctx, s, webgl::GL_TEXTURE_MAX_LOD, 7.25);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "all sampler params set");

        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_MIN_FILTER),
            webgl::GL_LINEAR_MIPMAP_LINEAR as! i32,
            "MIN_FILTER",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_MAG_FILTER),
            webgl::GL_NEAREST as! i32,
            "MAG_FILTER",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_WRAP_S),
            webgl::GL_CLAMP_TO_EDGE as! i32,
            "WRAP_S",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_WRAP_T),
            webgl::GL_MIRRORED_REPEAT as! i32,
            "WRAP_T",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_WRAP_R),
            webgl::GL_CLAMP_TO_EDGE as! i32,
            "WRAP_R",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_COMPARE_MODE),
            webgl::GL_COMPARE_REF_TO_TEXTURE as! i32,
            "COMPARE_MODE",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_i32(ctx, s, webgl::GL_TEXTURE_COMPARE_FUNC),
            webgl::GL_GREATER as! i32,
            "COMPARE_FUNC",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_f32(ctx, s, webgl::GL_TEXTURE_MIN_LOD),
            -3.5 as f32,
            "MIN_LOD f32",
        );
        sub.assert_eq(
            webgl::get_sampler_parameter_f32(ctx, s, webgl::GL_TEXTURE_MAX_LOD),
            7.25 as f32,
            "MAX_LOD f32",
        );

        // Invalid pname rejected.
        webgl::sampler_parameteri(ctx, s, 0xDEAD, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad sampler pname");

        // Deleted sampler is no longer valid and stale handle rejected.
        webgl::delete_sampler(ctx, s);
        sub.assert_false(webgl::is_sampler(ctx, s), "deleted sampler is_sampler=false");
        webgl::sampler_parameterf(ctx, s, webgl::GL_TEXTURE_MIN_LOD, 0.0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "stale sampler rejected");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_msaa_internalformat_blit_invalidate(t: lit::T&) {
    t.run("renderbuffer_storage_multisample & get_internalformat_parameter") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        let limits = webgl::WebGlLimits {
            max_vram_bytes:      512,
            max_viewport_width:  64,
            max_viewport_height: 64,
            ..
        };
        sub.assert_true(make_sw_ctx(ctx, 4, 4, limits), "create ctx (64B FB)");

        // get_internalformat_parameter
        var count_buf: i32[1] = [0; 1];
        let nw = webgl::get_internalformat_parameter(
            ctx,
            webgl::GL_RENDERBUFFER,
            webgl::GL_RGBA8,
            webgl::GL_NUM_SAMPLE_COUNTS,
            count_buf[..],
        );
        sub.assert_eq(nw, 1 as i32, "NUM_SAMPLE_COUNTS wrote 1");
        sub.assert_eq(count_buf[0], 3 as i32, "SoftwareNull supports 3 sample counts");

        var samples_buf: i32[4] = [0; 4];
        let ns = webgl::get_internalformat_parameter(
            ctx,
            webgl::GL_RENDERBUFFER,
            webgl::GL_RGBA8,
            webgl::GL_SAMPLES,
            samples_buf[..],
        );
        sub.assert_eq(ns, 3 as i32, "SAMPLES wrote 3");
        sub.assert_eq(samples_buf[0], 4 as i32, "top sample count 4");
        sub.assert_eq(samples_buf[1], 2 as i32, "mid sample count 2");
        sub.assert_eq(samples_buf[2], 1 as i32, "min sample count 1");

        let bad_if = webgl::get_internalformat_parameter(
            ctx,
            webgl::GL_TEXTURE_2D,
            webgl::GL_RGBA8,
            webgl::GL_SAMPLES,
            samples_buf[..],
        );
        sub.assert_eq(bad_if, 0 as i32, "bad target returns 0");
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad target INVALID_ENUM");

        // renderbuffer_storage_multisample: 4x4 RGBA8 x 4 samples = 256B.
        let rbo = webgl::create_renderbuffer(ctx);
        webgl::bind_renderbuffer(ctx, webgl::GL_RENDERBUFFER, rbo);
        let v0 = ctx.vram_bytes;
        webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 4, 4);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "4x MSAA RBO ok");
        sub.assert_eq(ctx.vram_bytes, v0 + 256, "VRAM scaled by samples (256B)");
        sub.assert_eq(
            webgl::get_renderbuffer_parameter(
                ctx,
                webgl::GL_RENDERBUFFER,
                webgl::GL_RENDERBUFFER_SAMPLES,
            ),
            4 as i32,
            "GL_RENDERBUFFER_SAMPLES == 4",
        );

        // Exceeding VRAM ceiling (8x8x4x4 = 1024B > 512B) rejected.
        webgl::renderbuffer_storage_multisample(ctx, webgl::GL_RENDERBUFFER, 4, webgl::GL_RGBA8, 8, 8);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_OUT_OF_MEMORY, "MSAA VRAM ceiling enforced");

        // Negative or excessive samples rejected.
        webgl::renderbuffer_storage_multisample(
            ctx,
            webgl::GL_RENDERBUFFER,
            -1,
            webgl::GL_RGBA8,
            2,
            2,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "negative samples rejected");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("blit_framebuffer (Copy, Flip, Scissor, Self-Overlap, Validation)") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        // Create source FBO with a 4x4 RGBA texture where pixel (x,y) = (x*60, y*60, 100, 255).
        let src_tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, src_tex);
        var src_px: u8[64] = [0; 64];
        for y in 4 {
            for x in 4 {
                let p = (y * 4 + x) * 4;
                src_px[p + 0] = (x * 60) as! u8;
                src_px[p + 1] = (y * 60) as! u8;
                src_px[p + 2] = 100;
                src_px[p + 3] = 255;
            }
        }
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            src_px[..],
        );
        let src_fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, src_fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            src_tex,
            0,
        );

        // Destination FBO with 4x4 RGBA texture.
        let dst_tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, dst_tex);
        let empty: const u8[:] = "";
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            empty,
        );
        let dst_fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_DRAW_FRAMEBUFFER, dst_fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_DRAW_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            dst_tex,
            0,
        );

        // 1) Horizontal flip blit from src_fbo -> dst_fbo: dst x=0 gets src x=3 (R=180).
        webgl::blit_framebuffer(
            ctx,
            0,
            0,
            4,
            4,
            4,
            0,
            0,
            4,
            webgl::GL_COLOR_BUFFER_BIT,
            webgl::GL_NEAREST,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "flipped blit ok");

        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, dst_fbo);
        var out: u8[64] = [0; 64];
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, out[..]);
        sub.assert_eq(out[0], 180 as u8, "flipped (0,0) R=180 (from src x=3)");
        sub.assert_eq(out[12], 0 as u8, "flipped (3,0) R=0 (from src x=0)");

        // 2) Scissored blit from src_fbo -> dst_fbo: only (0,0)-(2,2) overwritten with unflipped src.
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, src_fbo);
        webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
        webgl::scissor(ctx, 0, 0, 2, 2);
        webgl::blit_framebuffer(
            ctx,
            0,
            0,
            4,
            4,
            0,
            0,
            4,
            4,
            webgl::GL_COLOR_BUFFER_BIT,
            webgl::GL_NEAREST,
        );
        webgl::disable(ctx, webgl::GL_SCISSOR_TEST);

        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, dst_fbo);
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, out[..]);
        sub.assert_eq(out[0], 0 as u8, "inside scissor (0,0) overwritten R=0");
        sub.assert_eq(out[8], 60 as u8, "outside scissor (2,0) kept flipped R=60");

        // 3) Self-overlapping blit on src_fbo: shift x=[0..3) -> x=[1..4).
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, src_fbo);
        webgl::blit_framebuffer(
            ctx,
            0,
            0,
            3,
            4,
            1,
            0,
            4,
            4,
            webgl::GL_COLOR_BUFFER_BIT,
            webgl::GL_NEAREST,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "self-overlap blit ok");
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, out[..]);
        sub.assert_eq(out[4], 0 as u8, "self-overlap (1,0) got old (0,0) R=0");
        sub.assert_eq(out[8], 60 as u8, "self-overlap (2,0) got old (1,0) R=60");
        sub.assert_eq(out[12], 120 as u8, "self-overlap (3,0) got old (2,0) R=120");

        // 4) Validation: GL_LINEAR with depth mask -> INVALID_OPERATION, bad mask -> INVALID_VALUE, bad filter -> INVALID_ENUM.
        webgl::blit_framebuffer(
            ctx,
            0,
            0,
            2,
            2,
            0,
            0,
            2,
            2,
            webgl::GL_DEPTH_BUFFER_BIT,
            webgl::GL_LINEAR,
        );
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "linear depth blit rejected");
        webgl::blit_framebuffer(ctx, 0, 0, 2, 2, 0, 0, 2, 2, 0xFFFF0000, webgl::GL_NEAREST);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "bad blit mask rejected");
        webgl::blit_framebuffer(ctx, 0, 0, 2, 2, 0, 0, 2, 2, webgl::GL_COLOR_BUFFER_BIT, 0xDEAD);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "bad blit filter rejected");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("invalidate_framebuffer & invalidate_sub_framebuffer") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        let def_atts: u32[2] = [webgl::GL_COLOR, webgl::GL_DEPTH];
        webgl::invalidate_framebuffer(ctx, webgl::GL_FRAMEBUFFER, def_atts[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "invalidate default FB ok");
        webgl::invalidate_sub_framebuffer(ctx, webgl::GL_FRAMEBUFFER, def_atts[..], 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "invalidate_sub default FB ok");

        // FBO attachment enum on default FB -> INVALID_OPERATION.
        let fbo_atts: u32[1] = [webgl::GL_COLOR_ATTACHMENT0];
        webgl::invalidate_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo_atts[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "fbo att on default FB");

        // Negative dimensions -> INVALID_VALUE.
        webgl::invalidate_sub_framebuffer(ctx, webgl::GL_FRAMEBUFFER, def_atts[..], 0, 0, -1, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "negative dims rejected");

        // User FBO accepts COLOR_ATTACHMENT0 and rejects GL_COLOR.
        let fbo = webgl::create_framebuffer(ctx);
        webgl::bind_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo);
        webgl::invalidate_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo_atts[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "invalidate user FBO ok");
        webgl::invalidate_sub_framebuffer(ctx, webgl::GL_FRAMEBUFFER, fbo_atts[..], 0, 0, 2, 2);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "invalidate_sub user FBO ok");
        webgl::invalidate_framebuffer(ctx, webgl::GL_FRAMEBUFFER, def_atts[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "default att on user FBO");

        webgl::webgl_destroy_context(ctx);
    };
}

fn test_mrt_clear_buffer_and_read_pixels(t: lit::T&) {
    t.run("MRT draw_buffers, read_buffer & clear_bufferfv/iv/uiv/fi") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx");

        // Default FB draw_buffers & read_buffer validation.
        let def_back: u32[1] = [webgl::GL_BACK];
        let def_att0: u32[1] = [webgl::GL_COLOR_ATTACHMENT0];
        let def_two:  u32[2] = [webgl::GL_BACK, webgl::GL_NONE];
        webgl::draw_buffers(ctx, def_back[..]);
        webgl::read_buffer(ctx, webgl::GL_BACK);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "default FB GL_BACK ok");
        webgl::draw_buffers(ctx, def_att0[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "att0 on default FB");
        webgl::draw_buffers(ctx, def_two[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, ">1 draw_buffer default FB");
        webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "read att0 on default FB");

        // User MRT FBO with 2 RGBA8 texture attachments.
        let fbo = webgl::create_framebuffer(ctx);
        let t0 = webgl::create_texture(ctx);
        let t1 = webgl::create_texture(ctx);
        let empty: const u8[:] = "";
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, t0);
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            empty,
        );
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, t1);
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            4,
            4,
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
            t0,
            0,
        );
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT1,
            webgl::GL_TEXTURE_2D,
            t1,
            0,
        );

        let mrt: u32[2] = [webgl::GL_COLOR_ATTACHMENT0, webgl::GL_COLOR_ATTACHMENT1];
        webgl::draw_buffers(ctx, mrt[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "MRT draw_buffers ok");

        // Misordered attachment rejected.
        let bad_mrt: u32[1] = [webgl::GL_COLOR_ATTACHMENT1];
        webgl::draw_buffers(ctx, bad_mrt[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "misordered MRT rejected");

        // Clear drawbuffer 0 with clear_bufferfv (red), drawbuffer 1 with clear_bufferuiv (blue).
        let cf0: f32[4] = [1.0, 0.0, 0.0, 1.0];
        let cu1: u32[4] = [0, 50, 220, 255];
        webgl::clear_bufferfv(ctx, webgl::GL_COLOR, 0, cf0[..]);
        webgl::clear_bufferuiv(ctx, webgl::GL_COLOR, 1, cu1[..]);
        let cd: f32[1] = [1.0];
        let cs: i32[1] = [0];
        webgl::clear_bufferfv(ctx, webgl::GL_DEPTH, 0, cd[..]);
        webgl::clear_bufferiv(ctx, webgl::GL_STENCIL, 0, cs[..]);
        webgl::clear_bufferfi(ctx, webgl::GL_DEPTH_STENCIL, 0, 1.0, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "clear_buffer fv/iv/uiv/fi ok");

        // Apply scissor + color_mask (G masked off) and clear drawbuffer 1 with clear_bufferiv.
        webgl::enable(ctx, webgl::GL_SCISSOR_TEST);
        webgl::scissor(ctx, 0, 0, 2, 2);
        webgl::color_mask(ctx, true, false, true, true);
        let ci1: i32[4] = [180, 255, 90, 255];
        webgl::clear_bufferiv(ctx, webgl::GL_COLOR, 1, ci1[..]);
        webgl::color_mask(ctx, true, true, true, true);
        webgl::disable(ctx, webgl::GL_SCISSOR_TEST);

        // Verify attachment 0 vs attachment 1 pixels via read_buffer.
        var px: u8[64] = [0; 64];
        webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT0);
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
        sub.assert_eq(px[0], 255 as u8, "MRT att0 R=255");
        sub.assert_eq(px[2], 0 as u8, "MRT att0 B=0");

        webgl::read_buffer(ctx, webgl::GL_COLOR_ATTACHMENT1);
        webgl::read_pixels(ctx, 0, 0, 4, 4, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, px[..]);
        sub.assert_eq(px[0], 180 as u8, "MRT att1 (0,0) scissored R=180");
        sub.assert_eq(px[1], 50 as u8, "MRT att1 (0,0) G preserved by color_mask=50");
        sub.assert_eq(px[2], 90 as u8, "MRT att1 (0,0) scissored B=90");
        let p33 = (3 * 4 + 3) * 4;
        sub.assert_eq(px[p33 + 0], 0 as u8, "MRT att1 (3,3) outside scissor R=0");
        sub.assert_eq(px[p33 + 2], 220 as u8, "MRT att1 (3,3) outside scissor B=220");

        // Error cases on clear_buffer*.
        webgl::clear_bufferuiv(ctx, webgl::GL_DEPTH, 0, cu1[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_ENUM, "clear_bufferuiv GL_DEPTH");
        let short_f: f32[2] = [0.0, 0.0];
        webgl::clear_bufferfv(ctx, webgl::GL_COLOR, 0, short_f[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "short clear_bufferfv slice");
        webgl::clear_bufferfi(ctx, webgl::GL_DEPTH_STENCIL, 1, 1.0, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_VALUE, "clear_bufferfi drawbuffer!=0");

        webgl::webgl_destroy_context(ctx);
    };

    t.run("General read_pixels Formats, Active FBO Dims & read_pixels_pbo") { sub: lit::T& =>
        var ctx = webgl::WebGlContext { .. };
        sub.assert_true(make_sw_ctx(ctx, 4, 4), "create ctx (4x4 default FB)");

        // Clear default FB to (100, 150, 200, 250).
        let clr: u32[4] = [100, 150, 200, 250];
        webgl::clear_bufferuiv(ctx, webgl::GL_COLOR, 0, clr[..]);

        // Pack alignment 1 to test tightly packed RGB/RG/RED/ALPHA readback.
        webgl::pixel_storei(ctx, webgl::GL_PACK_ALIGNMENT, 1);

        var rgb: u8[12] = [0; 12];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RGB, webgl::GL_UNSIGNED_BYTE, rgb[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read_pixels RGB ok");
        sub.assert_eq(rgb[0], 100 as u8, "RGB R=100");
        sub.assert_eq(rgb[1], 150 as u8, "RGB G=150");
        sub.assert_eq(rgb[2], 200 as u8, "RGB B=200");

        var rg: u8[8] = [0; 8];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RG, webgl::GL_UNSIGNED_BYTE, rg[..]);
        sub.assert_eq(rg[0], 100 as u8, "RG R=100");
        sub.assert_eq(rg[1], 150 as u8, "RG G=150");

        var red: u8[4] = [0; 4];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RED, webgl::GL_UNSIGNED_BYTE, red[..]);
        sub.assert_eq(red[0], 100 as u8, "RED R=100");

        var alpha: u8[4] = [0; 4];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_ALPHA, webgl::GL_UNSIGNED_BYTE, alpha[..]);
        sub.assert_eq(alpha[0], 250 as u8, "ALPHA A=250");

        // Active READ_FRAMEBUFFER with larger dims (6x6) allows reading at (4,4).
        let fbo = webgl::create_framebuffer(ctx);
        let big_tex = webgl::create_texture(ctx);
        webgl::bind_texture(ctx, webgl::GL_TEXTURE_2D, big_tex);
        var big_px: u8[144] = [0; 144];
        fill_rgba_solid(big_px[..], 42, 84, 126, 255);
        webgl::tex_image_2d(
            ctx,
            webgl::GL_TEXTURE_2D,
            0,
            webgl::GL_RGBA8,
            6,
            6,
            0,
            webgl::GL_RGBA,
            webgl::GL_UNSIGNED_BYTE,
            big_px[..],
        );
        webgl::bind_framebuffer(ctx, webgl::GL_READ_FRAMEBUFFER, fbo);
        webgl::framebuffer_texture_2d(
            ctx,
            webgl::GL_READ_FRAMEBUFFER,
            webgl::GL_COLOR_ATTACHMENT0,
            webgl::GL_TEXTURE_2D,
            big_tex,
            0,
        );
        var sub_px: u8[16] = [0; 16];
        webgl::read_pixels(ctx, 4, 4, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, sub_px[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read_pixels uses active FBO 6x6 dims");
        sub.assert_eq(sub_px[0], 42 as u8, "active FBO R=42");
        sub.assert_eq(sub_px[1], 84 as u8, "active FBO G=84");

        // Undersized slice rejected.
        var tiny: u8[4] = [0; 4];
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, tiny[..]);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "undersized read_pixels dst");

        // read_pixels_pbo without bound PBO rejected.
        webgl::read_pixels_pbo(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 0);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "no pack PBO rejected");

        // Bind PIXEL_PACK_BUFFER (64 bytes), read 2x2 RGBA8 at offset 16, verify via get_buffer_sub_data.
        let pbo = webgl::create_buffer(ctx);
        webgl::bind_buffer(ctx, webgl::GL_PIXEL_PACK_BUFFER, pbo);
        webgl::buffer_data_alloc(ctx, webgl::GL_PIXEL_PACK_BUFFER, 64, webgl::GL_STREAM_READ);

        // Slice-based read_pixels rejected while PIXEL_PACK_BUFFER is bound.
        webgl::read_pixels(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, sub_px[..]);
        sub.assert_eq(
            webgl::get_error(ctx),
            webgl::GL_INVALID_OPERATION,
            "slice read_pixels rejected with pack PBO bound",
        );

        webgl::read_pixels_pbo(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 16);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_NO_ERROR, "read_pixels_pbo ok");

        var pbo_out: u8[16] = [0; 16];
        sub.assert_true(
            webgl::get_buffer_sub_data(ctx, webgl::GL_PIXEL_PACK_BUFFER, 16, pbo_out[..]),
            "get_buffer_sub_data from pack PBO",
        );
        sub.assert_eq(pbo_out[0], 42 as u8, "pack PBO R=42");
        sub.assert_eq(pbo_out[1], 84 as u8, "pack PBO G=84");
        sub.assert_eq(pbo_out[2], 126 as u8, "pack PBO B=126");
        sub.assert_eq(pbo_out[3], 255 as u8, "pack PBO A=255");

        // OOB pack PBO offset rejected.
        webgl::read_pixels_pbo(ctx, 0, 0, 2, 2, webgl::GL_RGBA, webgl::GL_UNSIGNED_BYTE, 56);
        sub.assert_eq(webgl::get_error(ctx), webgl::GL_INVALID_OPERATION, "OOB pack PBO rejected");

        webgl::webgl_destroy_context(ctx);
    };
}

fn main() {
    var runner = lit::new_runner("goose-webgl WebGL 2.0 Textures & FBO Suite", lit::Verbosity.Verbose);
    lit::run_case(runner, "1. tex_parameterf & copy_tex_*", test_tex_paramf_and_copy);
    lit::run_case(runner, "2. Compressed, Storage & 3D Textures", test_compressed_storage_and_3d);
    lit::run_case(runner, "3. PBO-Offset Texture Uploads (8 variants)", test_pbo_texture_uploads);
    lit::run_case(runner, "4. WebGL 2.0 Samplers", test_samplers_complete);
    lit::run_case(
        runner,
        "5. MSAA RBO, InternalFormat, Blit & Invalidate",
        test_msaa_internalformat_blit_invalidate,
    );
    lit::run_case(
        runner,
        "6. MRT, clearBuffer* & General/PBO readPixels",
        test_mrt_clear_buffer_and_read_pixels,
    );
    let ok = lit::finish(runner);
    assert(ok);
}
