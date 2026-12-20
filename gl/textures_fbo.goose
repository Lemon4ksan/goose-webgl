// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 textures (2D/3D/storage/compressed/copy/PBO), samplers,
// FBO/RBO MSAA/MRT/blit/clearBuffer/invalidate, and general readPixels.
namespace webgl;

import .constants;
import .state;
import .context;

const TF_U64_MAX:     u64 = 0xFFFFFFFFFFFFFFFF;
const TF_MAX_SAMPLES: i32 = 16;

// ---- C11 bridge extern declarations (shim/bridge_textures_fbo.c) -----------

extern fn native_tex_parameterf(
    handle: u32,
    target: u32,
    pname:  u32,
    param:  f32,
) = "webgl_bridge_tex_parameterf";
extern fn native_copy_tex_image_2d(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    x:               i32,
    y:               i32,
    width:           i32,
    height:          i32,
    border:          i32,
) = "webgl_bridge_copy_tex_image_2d";
extern fn native_copy_tex_sub_image_2d(
    handle:  u32,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    x:       i32,
    y:       i32,
    width:   i32,
    height:  i32,
) = "webgl_bridge_copy_tex_sub_image_2d";
extern fn native_copy_tex_sub_image_3d(
    handle:  u32,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    zoffset: i32,
    x:       i32,
    y:       i32,
    width:   i32,
    height:  i32,
) = "webgl_bridge_copy_tex_sub_image_3d";
extern fn native_compressed_tex_image_2d(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    data:            const u8[:],
) = "webgl_bridge_compressed_tex_image_2d";
extern fn native_compressed_tex_sub_image_2d(
    handle:  u32,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    width:   i32,
    height:  i32,
    format:  u32,
    data:    const u8[:],
) = "webgl_bridge_compressed_tex_sub_image_2d";
extern fn native_compressed_tex_image_3d(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    data:            const u8[:],
) = "webgl_bridge_compressed_tex_image_3d";
extern fn native_compressed_tex_sub_image_3d(
    handle:  u32,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    zoffset: i32,
    width:   i32,
    height:  i32,
    depth:   i32,
    format:  u32,
    data:    const u8[:],
) = "webgl_bridge_compressed_tex_sub_image_3d";
extern fn native_tex_storage_2d(
    handle:          u32,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) = "webgl_bridge_tex_storage_2d";
extern fn native_tex_storage_3d(
    handle:          u32,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
) = "webgl_bridge_tex_storage_3d";
extern fn native_tex_image_3d(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pixels:          const u8[:],
) = "webgl_bridge_tex_image_3d";
extern fn native_tex_sub_image_3d(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    pixel_type: u32,
    pixels:     const u8[:],
) = "webgl_bridge_tex_sub_image_3d";

extern fn native_tex_image_2d_pbo(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pbo_offset:      u64,
) = "webgl_bridge_tex_image_2d_pbo";
extern fn native_tex_sub_image_2d_pbo(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) = "webgl_bridge_tex_sub_image_2d_pbo";
extern fn native_tex_image_3d_pbo(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pbo_offset:      u64,
) = "webgl_bridge_tex_image_3d_pbo";
extern fn native_tex_sub_image_3d_pbo(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) = "webgl_bridge_tex_sub_image_3d_pbo";
extern fn native_compressed_tex_image_2d_pbo(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    image_size:      i32,
    pbo_offset:      u64,
) = "webgl_bridge_compressed_tex_image_2d_pbo";
extern fn native_compressed_tex_sub_image_2d_pbo(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    image_size: i32,
    pbo_offset: u64,
) = "webgl_bridge_compressed_tex_sub_image_2d_pbo";
extern fn native_compressed_tex_image_3d_pbo(
    handle:          u32,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    image_size:      i32,
    pbo_offset:      u64,
) = "webgl_bridge_compressed_tex_image_3d_pbo";
extern fn native_compressed_tex_sub_image_3d_pbo(
    handle:     u32,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    image_size: i32,
    pbo_offset: u64,
) = "webgl_bridge_compressed_tex_sub_image_3d_pbo";

extern fn native_is_sampler(handle: u32, id: u32) -> i32 = "webgl_bridge_is_sampler";
extern fn native_sampler_parameteri(
    handle: u32,
    id:     u32,
    pname:  u32,
    param:  i32,
) = "webgl_bridge_sampler_parameteri";
extern fn native_sampler_parameterf(
    handle: u32,
    id:     u32,
    pname:  u32,
    param:  f32,
) = "webgl_bridge_sampler_parameterf";
extern fn native_get_sampler_parameter_i32(
    handle: u32,
    id:     u32,
    pname:  u32,
) -> i32 = "webgl_bridge_get_sampler_parameter_i32";
extern fn native_get_sampler_parameter_f32(
    handle: u32,
    id:     u32,
    pname:  u32,
) -> f32 = "webgl_bridge_get_sampler_parameter_f32";

extern fn native_renderbuffer_storage_multisample(
    handle:          u32,
    target:          u32,
    samples:         i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) = "webgl_bridge_renderbuffer_storage_multisample";
extern fn native_get_internalformat_parameter(
    handle:          u32,
    target:          u32,
    internal_format: u32,
    pname:           u32,
    dst:             i32[:],
) -> i32 = "webgl_bridge_get_internalformat_parameter";
extern fn native_framebuffer_texture_layer(
    handle:     u32,
    target:     u32,
    attachment: u32,
    tex_id:     u32,
    level:      i32,
    layer:      i32,
) = "webgl_bridge_framebuffer_texture_layer";
extern fn native_blit_framebuffer(
    handle: u32,
    src_x0: i32,
    src_y0: i32,
    src_x1: i32,
    src_y1: i32,
    dst_x0: i32,
    dst_y0: i32,
    dst_x1: i32,
    dst_y1: i32,
    mask:   u32,
    filter: u32,
) = "webgl_bridge_blit_framebuffer";
extern fn native_read_buffer(handle: u32, src: u32) = "webgl_bridge_read_buffer";
extern fn native_draw_buffers(handle: u32, buffers: const u32[:]) = "webgl_bridge_draw_buffers";
extern fn native_clear_bufferfv(
    handle:     u32,
    buffer:     u32,
    drawbuffer: i32,
    values:     const f32[:],
) = "webgl_bridge_clear_bufferfv";
extern fn native_clear_bufferiv(
    handle:     u32,
    buffer:     u32,
    drawbuffer: i32,
    values:     const i32[:],
) = "webgl_bridge_clear_bufferiv";
extern fn native_clear_bufferuiv(
    handle:     u32,
    buffer:     u32,
    drawbuffer: i32,
    values:     const u32[:],
) = "webgl_bridge_clear_bufferuiv";
extern fn native_clear_bufferfi(
    handle:     u32,
    buffer:     u32,
    drawbuffer: i32,
    depth:      f32,
    stencil:    i32,
) = "webgl_bridge_clear_bufferfi";
extern fn native_invalidate_framebuffer(
    handle:      u32,
    target:      u32,
    attachments: const u32[:],
) = "webgl_bridge_invalidate_framebuffer";
extern fn native_invalidate_sub_framebuffer(
    handle:      u32,
    target:      u32,
    attachments: const u32[:],
    x:           i32,
    y:           i32,
    width:       i32,
    height:      i32,
) = "webgl_bridge_invalidate_sub_framebuffer";
extern fn native_read_pixels(
    handle:     u32,
    x:          i32,
    y:          i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    dst:        u8[:],
) = "webgl_bridge_read_pixels";
extern fn native_read_pixels_pbo(
    handle:     u32,
    x:          i32,
    y:          i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) = "webgl_bridge_read_pixels_pbo";

// ---- Private math, format, and state helpers -------------------------------

fn tf_require_webgl2(ctx: WebGlContext&) -> bool {
    guard is_webgl2_context(ctx) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn tf_mul_u64(a: u64, b: u64) -> u64, bool {
    if a == 0 || b == 0 {
        return 0, true;
    }
    if a > TF_U64_MAX / b {
        return 0, false;
    }
    return a * b, true;
}

fn tf_add_u64(a: u64, b: u64) -> u64, bool {
    if a > TF_U64_MAX - b {
        return 0, false;
    }
    return a + b, true;
}

fn tf_face_index(target: u32) -> i64 {
    if target >= GL_TEXTURE_CUBE_MAP_POSITIVE_X && target <= GL_TEXTURE_CUBE_MAP_NEGATIVE_Z {
        return target - GL_TEXTURE_CUBE_MAP_POSITIVE_X;
    }
    return 0;
}

fn tf_max_mip_levels(max_dim: i32) -> i32 {
    var d:      i32 = max_dim;
    var levels: i32 = 1;
    while d > 1 {
        d = d >> 1;
        levels += 1;
    }
    return levels;
}

fn tf_is_compressed_8b(fmt: u32) -> bool {
    return fmt == GL_COMPRESSED_R11_EAC || fmt == GL_COMPRESSED_SIGNED_R11_EAC ||
        fmt == GL_COMPRESSED_RGB8_ETC2 || fmt == GL_COMPRESSED_SRGB8_ETC2 ||
        fmt == GL_COMPRESSED_RGB8_PUNCHTHROUGH_ALPHA1_ETC2 ||
        fmt == GL_COMPRESSED_SRGB8_PUNCHTHROUGH_ALPHA1_ETC2 ||
        fmt == GL_COMPRESSED_RGB_S3TC_DXT1_EXT || fmt == GL_COMPRESSED_RGBA_S3TC_DXT1_EXT ||
        fmt == GL_COMPRESSED_RGB_ETC1_WEBGL || fmt == GL_COMPRESSED_RED_RGTC1_EXT ||
        fmt == GL_COMPRESSED_SIGNED_RED_RGTC1_EXT;
}

fn tf_is_compressed_16b(fmt: u32) -> bool {
    return fmt == GL_COMPRESSED_RG11_EAC || fmt == GL_COMPRESSED_SIGNED_RG11_EAC ||
        fmt == GL_COMPRESSED_RGBA8_ETC2_EAC || fmt == GL_COMPRESSED_SRGB8_ALPHA8_ETC2_EAC ||
        fmt == GL_COMPRESSED_RGBA_S3TC_DXT3_EXT || fmt == GL_COMPRESSED_RGBA_S3TC_DXT5_EXT ||
        fmt == GL_COMPRESSED_RED_GREEN_RGTC2_EXT || fmt == GL_COMPRESSED_SIGNED_RED_GREEN_RGTC2_EXT ||
        fmt == GL_COMPRESSED_RGBA_BPTC_UNORM_EXT || fmt == GL_COMPRESSED_SRGB_ALPHA_BPTC_UNORM_EXT ||
        fmt == GL_COMPRESSED_RGB_BPTC_SIGNED_FLOAT_EXT ||
        fmt == GL_COMPRESSED_RGB_BPTC_UNSIGNED_FLOAT_EXT ||
        fmt == GL_COMPRESSED_RGBA_ASTC_4X4_KHR || fmt == GL_COMPRESSED_SRGB8_ALPHA8_ASTC_4X4_KHR;
}

fn tf_compressed_block_bytes(fmt: u32) -> u64 {
    if tf_is_compressed_8b(fmt) { return 8; }
    if tf_is_compressed_16b(fmt) { return 16; }
    return 0;
}

fn tf_compressed_size_3d(fmt: u32, w: i32, h: i32, d: i32) -> u64, bool {
    let blk = tf_compressed_block_bytes(fmt);
    guard blk > 0 else { return 0, false; }
    if w == 0 || h == 0 || d == 0 {
        return 0, true;
    }
    let bx = ((w as u64) + 3) / 4;
    let by = ((h as u64) + 3) / 4;
    let bxy, ok1 = tf_mul_u64(bx, by);
    guard ok1 else { return 0, false; }
    let bxyz, ok2 = tf_mul_u64(bxy, d as u64);
    guard ok2 else { return 0, false; }
    return tf_mul_u64(bxyz, blk);
}

fn tf_is_unsized_format(fmt: u32) -> bool {
    return fmt == GL_ALPHA || fmt == GL_LUMINANCE || fmt == GL_LUMINANCE_ALPHA ||
        fmt == GL_RGB || fmt == GL_RGBA || fmt == GL_SRGB || fmt == GL_SRGB_ALPHA ||
        fmt == GL_DEPTH_COMPONENT || fmt == GL_DEPTH_STENCIL || fmt == GL_RED ||
        fmt == GL_RG || fmt == GL_RED_INTEGER || fmt == GL_RG_INTEGER ||
        fmt == GL_RGB_INTEGER || fmt == GL_RGBA_INTEGER;
}

fn tf_is_valid_storage_format(fmt: u32) -> bool {
    if tf_is_unsized_format(fmt) {
        return false;
    }
    return internal_format_bytes_per_pixel(fmt) > 0 || tf_compressed_block_bytes(fmt) > 0;
}

fn tf_copy_internal_bpp(fmt: u32) -> u64 {
    if fmt == GL_SRGB { return 3; }
    if fmt == GL_SRGB_ALPHA { return 4; }
    return internal_format_bytes_per_pixel(fmt);
}

fn tf_unpack_row_stride(ctx: WebGlContext&, width: i32, bpp: u64) -> u64, u64, bool {
    let row_pixels = if ctx.unpack_row_length > 0 { ctx.unpack_row_length as u64 } else { width as u64 };
    let align = if ctx.unpack_alignment > 0 { ctx.unpack_alignment as u64 } else { 4 };
    let row_raw, ok1 = tf_mul_u64(width as u64, bpp);
    guard ok1 else { return 0, 0, false; }
    let stride_raw, ok2 = tf_mul_u64(row_pixels, bpp);
    guard ok2 else { return 0, 0, false; }
    let padded, ok3 = tf_add_u64(stride_raw, align - 1);
    guard ok3 else { return 0, 0, false; }
    let row_stride = (padded / align) * align;
    guard row_stride > 0 else { return 0, 0, false; }
    return row_raw, row_stride, true;
}

fn tf_unpack_bytes_2d(ctx: WebGlContext&, width: i32, height: i32, bpp: u64) -> u64, bool {
    if width == 0 || height == 0 {
        return 0, true;
    }
    let row_raw, row_stride, ok0 = tf_unpack_row_stride(ctx, width, bpp);
    guard ok0 else { return 0, false; }
    let skip_rows_u: u64 = if ctx.unpack_skip_rows > 0 { ctx.unpack_skip_rows as u64 } else { 0 };
    let skip_px_u:   u64 = if ctx.unpack_skip_pixels > 0 { ctx.unpack_skip_pixels as u64 } else { 0 };
    let skip_r, ok1 = tf_mul_u64(skip_rows_u, row_stride);
    let skip_p, ok2 = tf_mul_u64(skip_px_u, bpp);
    let rows_bytes, ok3 = tf_mul_u64((height as u64) - 1, row_stride);
    guard ok1 && ok2 && ok3 else { return 0, false; }
    let s1, ok4 = tf_add_u64(skip_r, skip_p);
    let s2, ok5 = tf_add_u64(rows_bytes, row_raw);
    guard ok4 && ok5 else { return 0, false; }
    return tf_add_u64(s1, s2);
}

fn tf_unpack_bytes_3d(ctx: WebGlContext&, width: i32, height: i32, depth: i32, bpp: u64) -> u64, bool {
    if width == 0 || height == 0 || depth == 0 {
        return 0, true;
    }
    let base2d, ok0 = tf_unpack_bytes_2d(ctx, width, height, bpp);
    let _, row_stride, ok1 = tf_unpack_row_stride(ctx, width, bpp);
    guard ok0 && ok1 else { return 0, false; }
    let img_rows = if ctx.unpack_image_height > 0 { ctx.unpack_image_height as u64 } else { height as u64 };
    let slice_stride, ok2 = tf_mul_u64(img_rows, row_stride);
    guard ok2 else { return 0, false; }
    let skip_imgs_u: u64 = if ctx.unpack_skip_images > 0 { ctx.unpack_skip_images as u64 } else { 0 };
    let skip_i, ok3 = tf_mul_u64(skip_imgs_u, slice_stride);
    let depth_bytes, ok4 = tf_mul_u64((depth as u64) - 1, slice_stride);
    guard ok3 && ok4 else { return 0, false; }
    let s1, ok5 = tf_add_u64(base2d, skip_i);
    guard ok5 else { return 0, false; }
    return tf_add_u64(s1, depth_bytes);
}

fn tf_max_color_attachments(ctx: WebGlContext&) -> u32 {
    if ctx.max_color_attachments > 0 && ctx.max_color_attachments <= WEBGL_MAX_DRAW_BUFFERS {
        return ctx.max_color_attachments;
    }
    return 1;
}

// Defense(pack_overflow_math): checks every stride, padding, and skip product
// with tf_mul_u64/tf_add_u64 so crafted pixel-store state cannot wrap sizes.
// Cost: wrapping u64 lets undersized readback buffers bypass bounds checks.
fn tf_pack_bytes_2d(ctx: WebGlContext&, width: i32, height: i32, bpp: u64) -> u64, bool {
    if width == 0 || height == 0 {
        return 0, true;
    }
    let row_pixels = if ctx.pack_row_length > 0 { ctx.pack_row_length as u64 } else { width as u64 };
    let align = if ctx.pack_alignment > 0 { ctx.pack_alignment as u64 } else { 4 };
    let row_raw, ok1 = tf_mul_u64(width as u64, bpp);
    let stride_raw, ok2 = tf_mul_u64(row_pixels, bpp);
    guard ok1 && ok2 else { return 0, false; }
    let padded, ok3 = tf_add_u64(stride_raw, align - 1);
    guard ok3 else { return 0, false; }
    let row_stride = (padded / align) * align;
    let skip_rows_u: u64 = if ctx.pack_skip_rows > 0 { ctx.pack_skip_rows as u64 } else { 0 };
    let skip_px_u:   u64 = if ctx.pack_skip_pixels > 0 { ctx.pack_skip_pixels as u64 } else { 0 };
    let skip_r, ok4 = tf_mul_u64(skip_rows_u, row_stride);
    let skip_p, ok5 = tf_mul_u64(skip_px_u, bpp);
    let rows_bytes, ok6 = tf_mul_u64((height as u64) - 1, row_stride);
    guard ok4 && ok5 && ok6 else { return 0, false; }
    let s1, ok7 = tf_add_u64(skip_r, skip_p);
    let s2, ok8 = tf_add_u64(rows_bytes, row_raw);
    guard ok7 && ok8 else { return 0, false; }
    return tf_add_u64(s1, s2);
}

// Defense(pbo_bounds_sub): validates pbo_offset <= pbo_len and req_bytes <=
// pbo_len - pbo_offset against live buffer byte_len before issuing bridge calls.
// Cost: adding offset + req_bytes directly overflows u64 and reads past PBO end.
fn tf_check_unpack_pbo(ctx: WebGlContext&, pbo_offset: u64, req_bytes: u64) -> bool {
    let pidx, pok = lookup_buffer(ctx, ctx.bound_pixel_unpack_buffer);
    guard pok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let pbo_len = ctx.buffers[pidx].byte_len;
    guard pbo_offset <= pbo_len && req_bytes <= pbo_len - pbo_offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn tf_fbo_has_any_attachment(fbo: FboSlot&) -> bool {
    for i in 16 {
        if fbo.color_attachments[i] != WEBGL_HANDLE_NONE {
            return true;
        }
    }
    return fbo.depth_rbo != WEBGL_HANDLE_NONE || fbo.stencil_rbo != WEBGL_HANDLE_NONE ||
        fbo.depth_stencil_rbo != WEBGL_HANDLE_NONE;
}

// Invariant(read_fbo_validation): rejects GL_NONE read buffer, empty FBOs,
// out-of-range color attachment indices, and stale texture or RBO handles.
// Cost: invalid read targets reach the C bridge with dangling attachment IDs.
fn tf_check_read_fb(ctx: WebGlContext&) -> u32 {
    if ctx.bound_read_fbo == WEBGL_HANDLE_NONE {
        if ctx.read_buffer_mode == GL_NONE {
            return GL_INVALID_OPERATION;
        }
        return GL_NO_ERROR;
    }
    let fidx, fok = lookup_fbo(ctx, ctx.bound_read_fbo);
    guard fok else { return GL_INVALID_FRAMEBUFFER_OPERATION; }
    let fbo .= ctx.fbos[fidx];
    guard tf_fbo_has_any_attachment(fbo) else {
        return GL_INVALID_FRAMEBUFFER_OPERATION;
    }
    let max_ca = tf_max_color_attachments(ctx);
    if fbo.read_buffer == GL_NONE || fbo.read_buffer < GL_COLOR_ATTACHMENT0 ||
        fbo.read_buffer >= GL_COLOR_ATTACHMENT0 + max_ca {
        return GL_INVALID_OPERATION;
    }
    let ci = (fbo.read_buffer - GL_COLOR_ATTACHMENT0) as i64;
    let att_h = fbo.color_attachments[ci];
    guard att_h != WEBGL_HANDLE_NONE else { return GL_INVALID_OPERATION; }
    if fbo.color_is_rbo[ci] {
        let _, rok = lookup_rbo(ctx, att_h);
        return if rok { GL_NO_ERROR } else { GL_INVALID_OPERATION };
    }
    let _, tok = lookup_texture(ctx, att_h);
    return if tok { GL_NO_ERROR } else { GL_INVALID_OPERATION };
}

fn tf_is_tex_level_defined(slot: TextureSlot&, face: i64, level: i32) -> bool {
    let bit: u32 = (1 as u32) << (level as! u32);
    if (slot.defined_levels_mask & bit) != 0 {
        return true;
    }
    let cell = face * WEBGL_MAX_MIP_LEVELS + level;
    return slot.face_level_bytes[cell] > 0;
}

fn tf_apply_tex_level_vram(
    ctx:             WebGlContext&,
    idx:             i64,
    face:            i64,
    level:           i32,
    width:           i32,
    height:          i32,
    depth:           i32,
    internal_format: u32,
    bpp:             u64,
    req_bytes:       u64,
) -> bool {
    let slot .= ctx.textures[idx];
    let cell = face * WEBGL_MAX_MIP_LEVELS + level;
    let old_cell = slot.face_level_bytes[cell];
    guard vram_can_replace(ctx, old_cell, req_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return false;
    }
    vram_apply_replace(ctx, old_cell, req_bytes);
    slot.face_level_bytes[cell] = req_bytes;
    slot.face_bytes[face] = slot.face_bytes[face] - old_cell + req_bytes;
    slot.byte_len = slot.byte_len - old_cell + req_bytes;
    slot.defined_levels_mask |= (1 as u32) << (level as! u32);
    if level == 0 {
        slot.width = width as! u32;
        slot.height = height as! u32;
        slot.depth = depth as! u32;
        slot.internal_format = internal_format;
        slot.bpp = bpp;
    }
    return true;
}

fn tf_storage_level_bytes(
    internal_format: u32,
    blk:             i64,
    bpp:             i64,
    w:               i32,
    h:               i32,
    d:               i32,
) -> i64, bool {
    if blk > 0 {
        let b, ok = tf_compressed_size_3d(internal_format, w, h, d);
        guard ok && b <= 0x3FFFFFFFFFFFFFFF else { return 0, false; }
        return b as! i64, true;
    }
    let wh, ok1 = tf_mul_u64(w as u64, h as u64);
    let whd, ok2 = tf_mul_u64(wh, d as u64);
    let tot, ok3 = tf_mul_u64(whd, bpp as! u64);
    guard ok1 && ok2 && ok3 && tot <= 0x3FFFFFFFFFFFFFFF else { return 0, false; }
    return tot as! i64, true;
}

fn tf_halve_dim(v: i32) -> i32 {
    return if v > 1 { v >> 1 } else { 1 };
}

fn tf_calc_storage_pyramid(
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    out_lvl_bytes:   i64[:],
) -> i64, bool {
    for i in 16 { out_lvl_bytes[i] = 0; }
    let blk = tf_compressed_block_bytes(internal_format) as! i64;
    let bpp = if blk == 0 { internal_format_bytes_per_pixel(internal_format) as! i64 } else { 0 };
    var w: i32 = width;
    var h: i32 = height;
    var d: i32 = depth;
    let shrink_d = target == GL_TEXTURE_3D;
    var per_face: i64 = 0;
    let nlevels: i64 = levels;

    for lvl in 0..nlevels {
        let lvl_b, ok = tf_storage_level_bytes(internal_format, blk, bpp, w, h, d);
        guard ok && per_face <= 0x3FFFFFFFFFFFFFFF - lvl_b else { return 0, false; }
        out_lvl_bytes[lvl] = lvl_b;
        per_face += lvl_b;
        w = tf_halve_dim(w);
        h = tf_halve_dim(h);
        if shrink_d { d = tf_halve_dim(d); }
    }
    let faces: i64 = if target == GL_TEXTURE_CUBE_MAP { 6 } else { 1 };
    if per_face > 0x3FFFFFFFFFFFFFFF / faces {
        return 0, false;
    }
    return per_face * faces, true;
}

fn tf_write_storage_faces(slot: TextureSlot&, faces: i64, levels: i32, lvl_bytes: const i64[:]) {
    for i in 96 { slot.face_level_bytes[i] = 0; }
    for i in 6 { slot.face_bytes[i] = 0; }
    let nlevels: i64 = levels;
    for f in faces {
        var fsum: i64 = 0;
        let base = f * 16;
        for l in 0..nlevels {
            let lb = lvl_bytes[l];
            slot.face_level_bytes[base + l] = lb as! u64;
            fsum += lb;
        }
        slot.face_bytes[f] = fsum as! u64;
    }
}

fn tf_commit_storage_slot(
    ctx:             WebGlContext&,
    idx:             i64,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    lvl_bytes:       const i64[:],
    total_i64:       i64,
) -> bool {
    let total_bytes = total_i64 as! u64;
    let slot .= ctx.textures[idx];
    guard vram_can_replace(ctx, slot.byte_len, total_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return false;
    }
    vram_apply_replace(ctx, slot.byte_len, total_bytes);
    let faces: i64 = if target == GL_TEXTURE_CUBE_MAP { 6 } else { 1 };
    tf_write_storage_faces(slot, faces, levels, lvl_bytes);
    slot.byte_len = total_bytes;
    slot.width = width as! u32;
    slot.height = height as! u32;
    slot.depth = depth as! u32;
    slot.internal_format = internal_format;
    slot.bpp = internal_format_bytes_per_pixel(internal_format);
    slot.immutable = true;
    slot.levels = levels as! u32;
    var mask: u32 = 0;
    for l in 0..(levels as i64) {
        mask |= (1 as u32) << (l as! u32);
    }
    slot.defined_levels_mask = mask;
    slot.has_mipmaps = levels > 1;
    return true;
}

fn tf_is_tex_param_webgl2(pname: u32) -> bool {
    return pname == GL_TEXTURE_WRAP_R || pname == GL_TEXTURE_BASE_LEVEL ||
        pname == GL_TEXTURE_MAX_LEVEL || pname == GL_TEXTURE_MIN_LOD ||
        pname == GL_TEXTURE_MAX_LOD || pname == GL_TEXTURE_COMPARE_MODE ||
        pname == GL_TEXTURE_COMPARE_FUNC;
}

fn tf_is_tex_param_valid(ctx: WebGlContext&, pname: u32) -> bool {
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        return ctx.ext_anisotropic;
    }
    if pname == GL_TEXTURE_MIN_FILTER || pname == GL_TEXTURE_MAG_FILTER ||
        pname == GL_TEXTURE_WRAP_S || pname == GL_TEXTURE_WRAP_T {
        return true;
    }
    return is_webgl2_context(ctx) && tf_is_tex_param_webgl2(pname);
}

fn tf_apply_tex_paramf(slot: TextureSlot&, pname: u32, param: f32) {
    let iv = param as! i32;
    let uv = iv as! u32;
    if pname == GL_TEXTURE_MIN_LOD { slot.min_lod = param; }
    else if pname == GL_TEXTURE_MAX_LOD { slot.max_lod = param; }
    else if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { slot.max_anisotropy = param; }
    else if pname == GL_TEXTURE_MIN_FILTER { slot.min_filter = uv; }
    else if pname == GL_TEXTURE_MAG_FILTER { slot.mag_filter = uv; }
    else if pname == GL_TEXTURE_WRAP_S { slot.wrap_s = uv; }
    else if pname == GL_TEXTURE_WRAP_T { slot.wrap_t = uv; }
    else if pname == GL_TEXTURE_WRAP_R { slot.wrap_r = uv; }
    else if pname == GL_TEXTURE_BASE_LEVEL { slot.base_level = iv; }
    else if pname == GL_TEXTURE_MAX_LEVEL { slot.max_level = iv; }
    else if pname == GL_TEXTURE_COMPARE_MODE { slot.compare_mode = uv; }
    else if pname == GL_TEXTURE_COMPARE_FUNC { slot.compare_func = uv; }
}

fn tf_is_valid_sampler_pname(ctx: WebGlContext&, pname: u32) -> bool {
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        return ctx.ext_anisotropic;
    }
    return pname == GL_TEXTURE_MIN_FILTER || pname == GL_TEXTURE_MAG_FILTER ||
        pname == GL_TEXTURE_WRAP_S || pname == GL_TEXTURE_WRAP_T ||
        pname == GL_TEXTURE_WRAP_R || pname == GL_TEXTURE_MIN_LOD ||
        pname == GL_TEXTURE_MAX_LOD || pname == GL_TEXTURE_COMPARE_MODE ||
        pname == GL_TEXTURE_COMPARE_FUNC;
}

fn tf_record_fbo_attachment(slot: FboSlot&, attachment: u32, handle: u32) {
    if attachment >= GL_COLOR_ATTACHMENT0 && attachment <= GL_COLOR_ATTACHMENT15 {
        let ci = (attachment - GL_COLOR_ATTACHMENT0) as i64;
        slot.color_attachments[ci] = handle;
        slot.color_is_rbo[ci] = false;
        if ci == 0 {
            slot.color_tex = handle;
        }
    } else if attachment == GL_DEPTH_ATTACHMENT {
        slot.depth_rbo = handle;
        slot.depth_is_rbo = false;
    } else if attachment == GL_STENCIL_ATTACHMENT {
        slot.stencil_rbo = handle;
        slot.stencil_is_rbo = false;
    } else if attachment == GL_DEPTH_STENCIL_ATTACHMENT {
        slot.depth_stencil_rbo = handle;
        slot.depth_stencil_is_rbo = false;
    }
}

fn tf_is_valid_read_pixels_format(format: u32, webgl2: bool) -> bool {
    if format == GL_RGBA || format == GL_RGB || format == GL_ALPHA {
        return true;
    }
    if !webgl2 {
        return false;
    }
    return format == GL_RED || format == GL_RG || format == GL_RED_INTEGER ||
        format == GL_RG_INTEGER || format == GL_RGB_INTEGER || format == GL_RGBA_INTEGER;
}

fn tf_is_valid_read_pixels_type(pixel_type: u32, webgl2: bool) -> bool {
    if pixel_type == GL_UNSIGNED_BYTE || pixel_type == GL_UNSIGNED_SHORT_4_4_4_4 ||
        pixel_type == GL_UNSIGNED_SHORT_5_5_5_1 || pixel_type == GL_UNSIGNED_SHORT_5_6_5 ||
        pixel_type == GL_FLOAT || pixel_type == GL_HALF_FLOAT_OES {
        return true;
    }
    if !webgl2 {
        return false;
    }
    return pixel_type == GL_BYTE || pixel_type == GL_SHORT || pixel_type == GL_UNSIGNED_SHORT ||
        pixel_type == GL_INT || pixel_type == GL_UNSIGNED_INT || pixel_type == GL_HALF_FLOAT ||
        pixel_type == GL_UNSIGNED_INT_2_10_10_10_REV ||
        pixel_type == GL_UNSIGNED_INT_10F_11F_11F_REV ||
        pixel_type == GL_UNSIGNED_INT_5_9_9_9_REV;
}

fn tf_is_valid_internalformat(fmt: u32) -> bool {
    if fmt == GL_ALPHA || fmt == GL_LUMINANCE || fmt == GL_LUMINANCE_ALPHA {
        return false;
    }
    return rbo_bytes_per_pixel(fmt) > 0;
}

fn tf_check_one_invalidate_att(ctx: WebGlContext&, is_default: bool, att: u32) -> bool {
    let is_def_att = att == GL_COLOR || att == GL_DEPTH || att == GL_STENCIL;
    let is_fbo_att = is_valid_fbo_attachment_for_ctx(ctx, att);
    if is_default {
        if is_def_att { return true; }
        record_gl_error(ctx, if is_fbo_att { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
        return false;
    }
    if is_fbo_att { return true; }
    record_gl_error(ctx, if is_def_att { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
    return false;
}

fn tf_validate_invalidate_attachments(
    ctx:         WebGlContext&,
    is_default:  bool,
    attachments: const u32[:],
) -> bool {
    for att in attachments {
        guard tf_check_one_invalidate_att(ctx, is_default, att) else {
            return false;
        }
    }
    return true;
}

// ============================================================================
// 1. Textures (WebGL 1.0 + 2.0 + PBO)
// ============================================================================

fn tex_parameterf(ctx: WebGlContext&, target: u32, pname: u32, param: f32) {
    guard context_ready(ctx) else { return; }
    guard is_valid_texture_target_for_ctx(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard tf_is_tex_param_valid(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard param >= 1.0 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let th = bound_texture_for_target(ctx, target);
    let idx, ok = lookup_texture(ctx, th);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    tf_apply_tex_paramf(ctx.textures[idx], pname, param);
    native_tex_parameterf(ctx.native_handle, target, pname, param);
}

fn copy_tex_image_2d(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    x:               i32,
    y:               i32,
    width:           i32,
    height:          i32,
    border:          i32,
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if !is_webgl2_context(ctx) && level > 0 && (width > 0 || height > 0) {
        guard is_power_of_two(width) && is_power_of_two(height) else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let bpp = tf_copy_internal_bpp(internal_format);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let fb_err = tf_check_read_fb(ctx);
    guard fb_err == GL_NO_ERROR else {
        record_gl_error(ctx, fb_err);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let req_bytes = (width as u64) * (height as u64) * bpp;
    let face = tf_face_index(target);
    guard tf_apply_tex_level_vram(ctx, idx, face, level, width, height, 1, internal_format, bpp, req_bytes) else {
        return;
    }
    native_copy_tex_image_2d(ctx.native_handle, target, level, internal_format, x, y, width, height, border);
}

fn copy_tex_sub_image_2d(
    ctx:     WebGlContext&,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    x:       i32,
    y:       i32,
    width:   i32,
    height:  i32,
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let fb_err = tf_check_read_fb(ctx);
    guard fb_err == GL_NO_ERROR else {
        record_gl_error(ctx, fb_err);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    native_copy_tex_sub_image_2d(ctx.native_handle, target, level, xoffset, yoffset, x, y, width, height);
}

fn copy_tex_sub_image_3d(
    ctx:     WebGlContext&,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    zoffset: i32,
    x:       i32,
    y:       i32,
    width:   i32,
    height:  i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && zoffset >= 0 && width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let fb_err = tf_check_read_fb(ctx);
    guard fb_err == GL_NO_ERROR else {
        record_gl_error(ctx, fb_err);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height &&
            (zoffset as u64) < slot.depth else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    native_copy_tex_sub_image_3d(
        ctx.native_handle, target, level, xoffset, yoffset, zoffset, x, y, width, height,
    );
}

fn compressed_tex_image_2d(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    data:            const u8[:],
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) && tf_compressed_block_bytes(internal_format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(internal_format, width, height, 1);
    guard ok_sz && (data.len as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let face = tf_face_index(target);
    guard tf_apply_tex_level_vram(ctx, idx, face, level, width, height, 1, internal_format, 0, expected) else {
        return;
    }
    native_compressed_tex_image_2d(
        ctx.native_handle, target, level, internal_format, width, height, border, data,
    );
}

fn compressed_tex_sub_image_2d(
    ctx:     WebGlContext&,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    width:   i32,
    height:  i32,
    format:  u32,
    data:    const u8[:],
) {
    guard context_ready(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) && tf_compressed_block_bytes(format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    let face = tf_face_index(target);
    guard tf_is_tex_level_defined(slot, face, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let expected, ok_sz = tf_compressed_size_3d(format, width, height, 1);
    guard ok_sz && (data.len as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_compressed_tex_sub_image_2d(
        ctx.native_handle, target, level, xoffset, yoffset, width, height, format, data,
    );
}

fn compressed_tex_image_3d(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    data:            const u8[:],
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) && tf_compressed_block_bytes(internal_format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && depth >= 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (depth as u32) <= ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(internal_format, width, height, depth);
    guard ok_sz && (data.len as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard tf_apply_tex_level_vram(ctx, idx, 0, level, width, height, depth, internal_format, 0, expected) else {
        return;
    }
    native_compressed_tex_image_3d(
        ctx.native_handle, target, level, internal_format, width, height, depth, border, data,
    );
}

fn compressed_tex_sub_image_3d(
    ctx:     WebGlContext&,
    target:  u32,
    level:   i32,
    xoffset: i32,
    yoffset: i32,
    zoffset: i32,
    width:   i32,
    height:  i32,
    depth:   i32,
    format:  u32,
    data:    const u8[:],
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) && tf_compressed_block_bytes(format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && zoffset >= 0 &&
        width >= 0 && height >= 0 && depth >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    guard tf_is_tex_level_defined(slot, 0, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height &&
            (zoffset as u64) + (depth as u64) <= slot.depth else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let expected, ok_sz = tf_compressed_size_3d(format, width, height, depth);
    guard ok_sz && (data.len as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_compressed_tex_sub_image_3d(
        ctx.native_handle, target, level, xoffset, yoffset, zoffset, width, height, depth, format, data,
    );
}

fn tf_validate_storage_2d_args(
    ctx:             WebGlContext&,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) -> bool {
    guard (target == GL_TEXTURE_2D || target == GL_TEXTURE_CUBE_MAP) &&
        tf_is_valid_storage_format(internal_format) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard levels > 0 && levels <= (WEBGL_MAX_MIP_LEVELS as! i32) && width > 0 && height > 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (target != GL_TEXTURE_CUBE_MAP || width == height) else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    let max_dim = if width > height { width } else { height };
    guard levels <= tf_max_mip_levels(max_dim) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn tex_storage_2d(
    ctx:             WebGlContext&,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard tf_validate_storage_2d_args(ctx, target, levels, internal_format, width, height) else {
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var lvl_bytes: i64[16] = [0; 16];
    let total_bytes, ok_calc = tf_calc_storage_pyramid(
        target, levels, internal_format, width, height, 1, lvl_bytes[..],
    );
    guard ok_calc else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    guard tf_commit_storage_slot(
        ctx, idx, target, levels, internal_format, width, height, 1, lvl_bytes[..], total_bytes,
    ) else {
        return;
    }
    native_tex_storage_2d(ctx.native_handle, target, levels, internal_format, width, height);
}

fn tf_validate_storage_3d_args(
    ctx:             WebGlContext&,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
) -> bool {
    guard is_valid_tex_image_3d_target(target) && tf_is_valid_storage_format(internal_format) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard levels > 0 && levels <= (WEBGL_MAX_MIP_LEVELS as! i32) &&
        width > 0 && height > 0 && depth > 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (depth as u32) <= ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    let max_wh = if width > height { width } else { height };
    let max_dim = if target == GL_TEXTURE_3D && depth > max_wh { depth } else { max_wh };
    guard levels <= tf_max_mip_levels(max_dim) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn tex_storage_3d(
    ctx:             WebGlContext&,
    target:          u32,
    levels:          i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard tf_validate_storage_3d_args(ctx, target, levels, internal_format, width, height, depth) else {
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var lvl_bytes: i64[16] = [0; 16];
    let total_bytes, ok_calc = tf_calc_storage_pyramid(
        target, levels, internal_format, width, height, depth, lvl_bytes[..],
    );
    guard ok_calc else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    guard tf_commit_storage_slot(
        ctx, idx, target, levels, internal_format, width, height, depth, lvl_bytes[..], total_bytes,
    ) else {
        return;
    }
    native_tex_storage_3d(ctx.native_handle, target, levels, internal_format, width, height, depth);
}

fn tex_image_3d(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pixels:          const u8[:],
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && depth >= 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (depth as u32) <= ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if pixels.len > 0 {
        let unpack_req, ok_u = tf_unpack_bytes_3d(ctx, width, height, depth, bpp);
        guard ok_u && (pixels.len as u64) >= unpack_req else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
    }
    let wh, ok1 = tf_mul_u64(width as u64, height as u64);
    let whd, ok2 = tf_mul_u64(wh, depth as u64);
    let vram_req, ok3 = tf_mul_u64(whd, bpp);
    guard ok1 && ok2 && ok3 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    guard tf_apply_tex_level_vram(
        ctx, idx, 0, level, width, height, depth, internal_format, bpp, vram_req,
    ) else {
        return;
    }
    native_set_unpack_flags(
        ctx.native_handle,
        if ctx.unpack_flip_y { 1 } else { 0 },
        if ctx.unpack_premultiply_alpha { 1 } else { 0 },
    );
    native_tex_image_3d(
        ctx.native_handle, target, level, internal_format, width, height, depth, border,
        format, pixel_type, pixels,
    );
}

fn tex_sub_image_3d(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    pixel_type: u32,
    pixels:     const u8[:],
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && zoffset >= 0 &&
        width >= 0 && height >= 0 && depth >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard ctx.bound_pixel_unpack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    guard tf_is_tex_level_defined(slot, 0, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height &&
            (zoffset as u64) + (depth as u64) <= slot.depth else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let unpack_req, ok_u = tf_unpack_bytes_3d(ctx, width, height, depth, bpp);
    guard ok_u && (pixels.len as u64) >= unpack_req else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_set_unpack_flags(
        ctx.native_handle,
        if ctx.unpack_flip_y { 1 } else { 0 },
        if ctx.unpack_premultiply_alpha { 1 } else { 0 },
    );
    native_tex_sub_image_3d(
        ctx.native_handle, target, level, xoffset, yoffset, zoffset, width, height, depth,
        format, pixel_type, pixels,
    );
}

// ---- PBO-offset texture variants (WebGL 2.0) -------------------------------

fn tex_image_2d_pbo(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pbo_offset:      u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && pbo_offset <= 0x7FFFFFFFFFFFFFFF &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let pbo_req, ok_u = tf_unpack_bytes_2d(ctx, width, height, bpp);
    guard ok_u && tf_check_unpack_pbo(ctx, pbo_offset, pbo_req) else {
        if !ok_u { record_gl_error(ctx, GL_INVALID_OPERATION); }
        return;
    }
    let vram_req = (width as u64) * (height as u64) * bpp;
    let face = tf_face_index(target);
    guard tf_apply_tex_level_vram(
        ctx, idx, face, level, width, height, 1, internal_format, bpp, vram_req,
    ) else {
        return;
    }
    native_tex_image_2d_pbo(
        ctx.native_handle, target, level, internal_format, width, height, border,
        format, pixel_type, pbo_offset,
    );
}

fn tex_sub_image_2d_pbo(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && width >= 0 && height >= 0 &&
        pbo_offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    let face = tf_face_index(target);
    guard tf_is_tex_level_defined(slot, face, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let pbo_req, ok_u = tf_unpack_bytes_2d(ctx, width, height, bpp);
    guard ok_u && tf_check_unpack_pbo(ctx, pbo_offset, pbo_req) else {
        if !ok_u { record_gl_error(ctx, GL_INVALID_OPERATION); }
        return;
    }
    native_tex_sub_image_2d_pbo(
        ctx.native_handle, target, level, xoffset, yoffset, width, height, format, pixel_type, pbo_offset,
    );
}

fn tex_image_3d_pbo(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    format:          u32,
    pixel_type:      u32,
    pbo_offset:      u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && depth >= 0 && pbo_offset <= 0x7FFFFFFFFFFFFFFF &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (depth as u32) <= ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let pbo_req, ok_u = tf_unpack_bytes_3d(ctx, width, height, depth, bpp);
    guard ok_u && tf_check_unpack_pbo(ctx, pbo_offset, pbo_req) else {
        if !ok_u { record_gl_error(ctx, GL_INVALID_OPERATION); }
        return;
    }
    let wh, ok1 = tf_mul_u64(width as u64, height as u64);
    let whd, ok2 = tf_mul_u64(wh, depth as u64);
    let vram_req, ok3 = tf_mul_u64(whd, bpp);
    guard ok1 && ok2 && ok3 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    guard tf_apply_tex_level_vram(
        ctx, idx, 0, level, width, height, depth, internal_format, bpp, vram_req,
    ) else {
        return;
    }
    native_tex_image_3d_pbo(
        ctx.native_handle, target, level, internal_format, width, height, depth, border,
        format, pixel_type, pbo_offset,
    );
}

fn tex_sub_image_3d_pbo(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && zoffset >= 0 &&
        width >= 0 && height >= 0 && depth >= 0 && pbo_offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    guard tf_is_tex_level_defined(slot, 0, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height &&
            (zoffset as u64) + (depth as u64) <= slot.depth else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let pbo_req, ok_u = tf_unpack_bytes_3d(ctx, width, height, depth, bpp);
    guard ok_u && tf_check_unpack_pbo(ctx, pbo_offset, pbo_req) else {
        if !ok_u { record_gl_error(ctx, GL_INVALID_OPERATION); }
        return;
    }
    native_tex_sub_image_3d_pbo(
        ctx.native_handle, target, level, xoffset, yoffset, zoffset, width, height, depth,
        format, pixel_type, pbo_offset,
    );
}

fn compressed_tex_image_2d_pbo(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    border:          i32,
    image_size:      i32,
    pbo_offset:      u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) && tf_compressed_block_bytes(internal_format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && image_size >= 0 && pbo_offset <= 0x7FFFFFFFFFFFFFFF &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(internal_format, width, height, 1);
    guard ok_sz && (image_size as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard tf_check_unpack_pbo(ctx, pbo_offset, expected) else { return; }
    let face = tf_face_index(target);
    guard tf_apply_tex_level_vram(
        ctx, idx, face, level, width, height, 1, internal_format, 0, expected,
    ) else {
        return;
    }
    native_compressed_tex_image_2d_pbo(
        ctx.native_handle, target, level, internal_format, width, height, border, image_size, pbo_offset,
    );
}

fn compressed_tex_sub_image_2d_pbo(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    width:      i32,
    height:     i32,
    format:     u32,
    image_size: i32,
    pbo_offset: u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_2d_target(target) && tf_compressed_block_bytes(format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && width >= 0 && height >= 0 &&
        image_size >= 0 && pbo_offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(format, width, height, 1);
    guard ok_sz && (image_size as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    let face = tf_face_index(target);
    guard tf_is_tex_level_defined(slot, face, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    guard tf_check_unpack_pbo(ctx, pbo_offset, expected) else { return; }
    native_compressed_tex_sub_image_2d_pbo(
        ctx.native_handle, target, level, xoffset, yoffset, width, height, format, image_size, pbo_offset,
    );
}

fn compressed_tex_image_3d_pbo(
    ctx:             WebGlContext&,
    target:          u32,
    level:           i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
    depth:           i32,
    border:          i32,
    image_size:      i32,
    pbo_offset:      u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) && tf_compressed_block_bytes(internal_format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) && border == 0 &&
        width >= 0 && height >= 0 && depth >= 0 && image_size >= 0 &&
        pbo_offset <= 0x7FFFFFFFFFFFFFFF &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height &&
        (depth as u32) <= ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(internal_format, width, height, depth);
    guard ok_sz && (image_size as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok && !ctx.textures[idx].immutable else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard tf_check_unpack_pbo(ctx, pbo_offset, expected) else { return; }
    guard tf_apply_tex_level_vram(
        ctx, idx, 0, level, width, height, depth, internal_format, 0, expected,
    ) else {
        return;
    }
    native_compressed_tex_image_3d_pbo(
        ctx.native_handle, target, level, internal_format, width, height, depth, border,
        image_size, pbo_offset,
    );
}

fn compressed_tex_sub_image_3d_pbo(
    ctx:        WebGlContext&,
    target:     u32,
    level:      i32,
    xoffset:    i32,
    yoffset:    i32,
    zoffset:    i32,
    width:      i32,
    height:     i32,
    depth:      i32,
    format:     u32,
    image_size: i32,
    pbo_offset: u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_tex_image_3d_target(target) && tf_compressed_block_bytes(format) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        xoffset >= 0 && yoffset >= 0 && zoffset >= 0 &&
        width >= 0 && height >= 0 && depth >= 0 && image_size >= 0 &&
        pbo_offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let expected, ok_sz = tf_compressed_size_3d(format, width, height, depth);
    guard ok_sz && (image_size as u64) == expected else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_texture(ctx, bound_texture_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.textures[idx];
    guard tf_is_tex_level_defined(slot, 0, level) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if level == 0 {
        guard (xoffset as u64) + (width as u64) <= slot.width &&
            (yoffset as u64) + (height as u64) <= slot.height &&
            (zoffset as u64) + (depth as u64) <= slot.depth else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    guard tf_check_unpack_pbo(ctx, pbo_offset, expected) else { return; }
    native_compressed_tex_sub_image_3d_pbo(
        ctx.native_handle, target, level, xoffset, yoffset, zoffset, width, height, depth,
        format, image_size, pbo_offset,
    );
}

// ============================================================================
// 2. Samplers (WebGL 2.0)
// ============================================================================

fn is_sampler(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return false; }
    if handle == WEBGL_HANDLE_NONE {
        return false;
    }
    let idx, ok = lookup_sampler(ctx, handle);
    guard ok else { return false; }
    return native_is_sampler(ctx.native_handle, ctx.samplers[idx].native_id) != 0;
}

fn sampler_parameteri(ctx: WebGlContext&, sampler: u32, pname: u32, param: i32) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard tf_is_valid_sampler_pname(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard param >= 1 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let idx, ok = lookup_sampler(ctx, sampler);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.samplers[idx];
    let uv = param as! u32;
    if pname == GL_TEXTURE_MIN_FILTER { slot.min_filter = uv; }
    else if pname == GL_TEXTURE_MAG_FILTER { slot.mag_filter = uv; }
    else if pname == GL_TEXTURE_WRAP_S { slot.wrap_s = uv; }
    else if pname == GL_TEXTURE_WRAP_T { slot.wrap_t = uv; }
    else if pname == GL_TEXTURE_WRAP_R { slot.wrap_r = uv; }
    else if pname == GL_TEXTURE_MIN_LOD { slot.min_lod = param; }
    else if pname == GL_TEXTURE_MAX_LOD { slot.max_lod = param; }
    else if pname == GL_TEXTURE_COMPARE_MODE { slot.compare_mode = uv; }
    else if pname == GL_TEXTURE_COMPARE_FUNC { slot.compare_func = uv; }
    else if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { slot.max_anisotropy = param; }
    native_sampler_parameteri(ctx.native_handle, slot.native_id, pname, param);
}

fn sampler_parameterf(ctx: WebGlContext&, sampler: u32, pname: u32, param: f32) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard tf_is_valid_sampler_pname(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT {
        guard param >= 1.0 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    let idx, ok = lookup_sampler(ctx, sampler);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.samplers[idx];
    let uv = (param as! i32) as! u32;
    if pname == GL_TEXTURE_MIN_LOD { slot.min_lod = param; }
    else if pname == GL_TEXTURE_MAX_LOD { slot.max_lod = param; }
    else if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { slot.max_anisotropy = param; }
    else if pname == GL_TEXTURE_MIN_FILTER { slot.min_filter = uv; }
    else if pname == GL_TEXTURE_MAG_FILTER { slot.mag_filter = uv; }
    else if pname == GL_TEXTURE_WRAP_S { slot.wrap_s = uv; }
    else if pname == GL_TEXTURE_WRAP_T { slot.wrap_t = uv; }
    else if pname == GL_TEXTURE_WRAP_R { slot.wrap_r = uv; }
    else if pname == GL_TEXTURE_COMPARE_MODE { slot.compare_mode = uv; }
    else if pname == GL_TEXTURE_COMPARE_FUNC { slot.compare_func = uv; }
    native_sampler_parameterf(ctx.native_handle, slot.native_id, pname, param);
}

fn get_sampler_parameter_i32(ctx: WebGlContext&, sampler: u32, pname: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) && tf_require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard tf_is_valid_sampler_pname(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0;
    }
    let idx, ok = lookup_sampler(ctx, sampler);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0;
    }
    let slot .= ctx.samplers[idx];
    if ctx.active_backend == WebGlActiveBackend.AngleGles3 {
        return native_get_sampler_parameter_i32(ctx.native_handle, slot.native_id, pname);
    }
    if pname == GL_TEXTURE_MIN_FILTER { return slot.min_filter as! i32; }
    if pname == GL_TEXTURE_MAG_FILTER { return slot.mag_filter as! i32; }
    if pname == GL_TEXTURE_WRAP_S { return slot.wrap_s as! i32; }
    if pname == GL_TEXTURE_WRAP_T { return slot.wrap_t as! i32; }
    if pname == GL_TEXTURE_WRAP_R { return slot.wrap_r as! i32; }
    if pname == GL_TEXTURE_MIN_LOD { return slot.min_lod as! i32; }
    if pname == GL_TEXTURE_MAX_LOD { return slot.max_lod as! i32; }
    if pname == GL_TEXTURE_COMPARE_MODE { return slot.compare_mode as! i32; }
    if pname == GL_TEXTURE_COMPARE_FUNC { return slot.compare_func as! i32; }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { return slot.max_anisotropy as! i32; }
    ctx.last_query_ok = false;
    return 0;
}

fn get_sampler_parameter_f32(ctx: WebGlContext&, sampler: u32, pname: u32) -> f32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) && tf_require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0.0;
    }
    guard tf_is_valid_sampler_pname(ctx, pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0.0;
    }
    let idx, ok = lookup_sampler(ctx, sampler);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0.0;
    }
    let slot .= ctx.samplers[idx];
    if ctx.active_backend == WebGlActiveBackend.AngleGles3 {
        return native_get_sampler_parameter_f32(ctx.native_handle, slot.native_id, pname);
    }
    if pname == GL_TEXTURE_MIN_LOD { return slot.min_lod; }
    if pname == GL_TEXTURE_MAX_LOD { return slot.max_lod; }
    if pname == GL_TEXTURE_MAX_ANISOTROPY_EXT { return slot.max_anisotropy; }
    if pname == GL_TEXTURE_MIN_FILTER { return slot.min_filter as! i32; }
    if pname == GL_TEXTURE_MAG_FILTER { return slot.mag_filter as! i32; }
    if pname == GL_TEXTURE_WRAP_S { return slot.wrap_s as! i32; }
    if pname == GL_TEXTURE_WRAP_T { return slot.wrap_t as! i32; }
    if pname == GL_TEXTURE_WRAP_R { return slot.wrap_r as! i32; }
    if pname == GL_TEXTURE_COMPARE_MODE { return slot.compare_mode as! i32; }
    if pname == GL_TEXTURE_COMPARE_FUNC { return slot.compare_func as! i32; }
    ctx.last_query_ok = false;
    return 0.0;
}

// ============================================================================
// 3. FBO / RBO / MSAA / MRT / Blit / ClearBuffer / Invalidate / ReadPixels
// ============================================================================

fn renderbuffer_storage_multisample(
    ctx:             WebGlContext&,
    target:          u32,
    samples:         i32,
    internal_format: u32,
    width:           i32,
    height:          i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard target == GL_RENDERBUFFER else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard samples >= 0 && samples <= TF_MAX_SAMPLES && width >= 0 && height >= 0 &&
        (width as u32) <= ctx.limits.max_viewport_width &&
        (height as u32) <= ctx.limits.max_viewport_height else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let bpp = rbo_bytes_per_pixel(internal_format);
    guard bpp > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_rbo(ctx, ctx.bound_rbo);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let eff_samples: u64 = if samples == 0 { 1 } else { samples as u64 };
    let wh, ok1 = tf_mul_u64(width as u64, height as u64);
    let whb, ok2 = tf_mul_u64(wh, bpp);
    let req_bytes, ok3 = tf_mul_u64(whb, eff_samples);
    let slot .= ctx.rbos[idx];
    guard ok1 && ok2 && ok3 && vram_can_replace(ctx, slot.byte_len, req_bytes) else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return;
    }
    vram_apply_replace(ctx, slot.byte_len, req_bytes);
    slot.internal_format = internal_format;
    slot.width = width as! u32;
    slot.height = height as! u32;
    slot.samples = samples as! u32;
    slot.byte_len = req_bytes;
    native_renderbuffer_storage_multisample(
        ctx.native_handle, target, samples, internal_format, width, height,
    );
}

fn get_internalformat_parameter(
    ctx:             WebGlContext&,
    target:          u32,
    internal_format: u32,
    pname:           u32,
    dst:             i32[:],
) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) && tf_require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    let pname_ok = pname == GL_SAMPLES || (!ctx.defer_async_queries && pname == GL_NUM_SAMPLE_COUNTS);
    guard target == GL_RENDERBUFFER && pname_ok && tf_is_valid_internalformat(internal_format) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0;
    }
    guard dst.len > 0 else { return 0; }
    return native_get_internalformat_parameter(ctx.native_handle, target, internal_format, pname, dst);
}

fn framebuffer_texture_layer(
    ctx:        WebGlContext&,
    target:     u32,
    attachment: u32,
    texture:    u32,
    level:      i32,
    layer:      i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) && is_valid_fbo_attachment_for_ctx(ctx, attachment) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard level >= 0 && level < (WEBGL_MAX_MIP_LEVELS as! i32) &&
        layer >= 0 && (layer as u32) < ctx.limits.max_viewport_width else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let fbo_handle = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    let fidx, fok = lookup_fbo(ctx, fbo_handle);
    guard fok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var tex_nid: u32 = 0;
    if texture != WEBGL_HANDLE_NONE {
        let tidx, tok = lookup_texture(ctx, texture);
        guard tok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        let tslot .= ctx.textures[tidx];
        guard tslot.target == 0 || is_valid_tex_image_3d_target(tslot.target) else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        tex_nid = tslot.native_id;
    }
    tf_record_fbo_attachment(ctx.fbos[fidx], attachment, texture);
    native_framebuffer_texture_layer(ctx.native_handle, target, attachment, tex_nid, level, layer);
}

fn blit_framebuffer(
    ctx:    WebGlContext&,
    src_x0: i32,
    src_y0: i32,
    src_x1: i32,
    src_y1: i32,
    dst_x0: i32,
    dst_y0: i32,
    dst_x1: i32,
    dst_y1: i32,
    mask:   u32,
    filter: u32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    let allowed = GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT | GL_STENCIL_BUFFER_BIT;
    guard (mask & ~allowed) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard filter == GL_NEAREST || filter == GL_LINEAR else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    if filter == GL_LINEAR && (mask & (GL_DEPTH_BUFFER_BIT | GL_STENCIL_BUFFER_BIT)) != 0 {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_read_fbo != WEBGL_HANDLE_NONE {
        let _, rok = lookup_fbo(ctx, ctx.bound_read_fbo);
        guard rok else {
            record_gl_error(ctx, GL_INVALID_FRAMEBUFFER_OPERATION);
            return;
        }
    }
    if ctx.bound_draw_fbo != WEBGL_HANDLE_NONE {
        let _, dok = lookup_fbo(ctx, ctx.bound_draw_fbo);
        guard dok else {
            record_gl_error(ctx, GL_INVALID_FRAMEBUFFER_OPERATION);
            return;
        }
    }
    native_blit_framebuffer(
        ctx.native_handle, src_x0, src_y0, src_x1, src_y1, dst_x0, dst_y0, dst_x1, dst_y1, mask, filter,
    );
}

fn tf_read_buffer_default(ctx: WebGlContext&, src: u32) {
    let is_color_att = src >= GL_COLOR_ATTACHMENT0 && src <= GL_COLOR_ATTACHMENT0 + 31;
    if src != GL_NONE && src != GL_BACK {
        record_gl_error(ctx, if is_color_att { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
        return;
    }
    ctx.read_buffer_mode = src;
    native_read_buffer(ctx.native_handle, src);
}

fn tf_read_buffer_fbo(ctx: WebGlContext&, src: u32) {
    let fidx, fok = lookup_fbo(ctx, ctx.bound_read_fbo);
    guard fok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let max_ca = tf_max_color_attachments(ctx);
    let is_valid_ca = src >= GL_COLOR_ATTACHMENT0 && src < GL_COLOR_ATTACHMENT0 + max_ca;
    if src != GL_NONE && !is_valid_ca {
        let is_oob_ca = src >= GL_COLOR_ATTACHMENT0 + max_ca && src <= GL_COLOR_ATTACHMENT0 + 31;
        record_gl_error(ctx, if src == GL_BACK || is_oob_ca { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
        return;
    }
    ctx.fbos[fidx].read_buffer = src;
    native_read_buffer(ctx.native_handle, src);
}

fn read_buffer(ctx: WebGlContext&, src: u32) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    if ctx.bound_read_fbo == WEBGL_HANDLE_NONE {
        tf_read_buffer_default(ctx, src);
        return;
    }
    tf_read_buffer_fbo(ctx, src);
}

fn tf_validate_fbo_draw_buffers(ctx: WebGlContext&, buffers: const u32[:]) -> bool {
    let max_ca = tf_max_color_attachments(ctx);
    for b, i in buffers {
        let expected = GL_COLOR_ATTACHMENT0 + (i as! u32);
        if b == GL_NONE || b == expected {
            continue;
        }
        let is_att = b == GL_BACK || (b >= GL_COLOR_ATTACHMENT0 && b < GL_COLOR_ATTACHMENT0 + max_ca);
        record_gl_error(ctx, if is_att { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
        return false;
    }
    return true;
}

fn tf_draw_buffers_default(ctx: WebGlContext&, buffers: const u32[:]) {
    guard buffers.len <= 1 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var b0: u32 = GL_NONE;
    if buffers.len == 1 {
        b0 = buffers[0];
        if b0 != GL_NONE && b0 != GL_BACK {
            let max_ca = tf_max_color_attachments(ctx);
            let is_att = b0 >= GL_COLOR_ATTACHMENT0 && b0 < GL_COLOR_ATTACHMENT0 + max_ca;
            record_gl_error(ctx, if is_att { GL_INVALID_OPERATION } else { GL_INVALID_ENUM });
            return;
        }
    }
    ctx.draw_buffers[0] = b0;
    for i in 1..16 { ctx.draw_buffers[i] = GL_NONE; }
    native_draw_buffers(ctx.native_handle, buffers);
}

fn tf_draw_buffers_fbo(ctx: WebGlContext&, buffers: const u32[:]) {
    let fidx, fok = lookup_fbo(ctx, ctx.bound_draw_fbo);
    guard fok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard tf_validate_fbo_draw_buffers(ctx, buffers) else { return; }
    let fbo .= ctx.fbos[fidx];
    for i in 16 {
        fbo.draw_buffers[i] = if i < buffers.len { buffers[i] } else { GL_NONE };
    }
    native_draw_buffers(ctx.native_handle, buffers);
}

fn draw_buffers(ctx: WebGlContext&, buffers: const u32[:]) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    let max_ca = tf_max_color_attachments(ctx);
    guard buffers.len >= 0 && (buffers.len as u32) <= max_ca else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if ctx.bound_draw_fbo == WEBGL_HANDLE_NONE {
        tf_draw_buffers_default(ctx, buffers);
        return;
    }
    tf_draw_buffers_fbo(ctx, buffers);
}

fn clear_bufferfv(ctx: WebGlContext&, buffer: u32, drawbuffer: i32, values: const f32[:]) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    if buffer == GL_COLOR {
        let max_ca = tf_max_color_attachments(ctx) as! i32;
        guard drawbuffer >= 0 && drawbuffer < max_ca && values.len >= 4 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        if ctx.active_backend == WebGlActiveBackend.SoftwareNull &&
            ctx.bound_draw_fbo == WEBGL_HANDLE_NONE && ctx.draw_buffers[0] == GL_NONE {
            return;
        }
    } else if buffer == GL_DEPTH {
        guard drawbuffer == 0 && values.len >= 1 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    } else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_clear_bufferfv(ctx.native_handle, buffer, drawbuffer, values);
}

fn clear_bufferiv(ctx: WebGlContext&, buffer: u32, drawbuffer: i32, values: const i32[:]) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    if buffer == GL_COLOR {
        let max_ca = tf_max_color_attachments(ctx) as! i32;
        guard drawbuffer >= 0 && drawbuffer < max_ca && values.len >= 4 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        if ctx.active_backend == WebGlActiveBackend.SoftwareNull &&
            ctx.bound_draw_fbo == WEBGL_HANDLE_NONE && ctx.draw_buffers[0] == GL_NONE {
            return;
        }
    } else if buffer == GL_STENCIL {
        guard drawbuffer == 0 && values.len >= 1 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    } else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    native_clear_bufferiv(ctx.native_handle, buffer, drawbuffer, values);
}

fn clear_bufferuiv(ctx: WebGlContext&, buffer: u32, drawbuffer: i32, values: const u32[:]) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard buffer == GL_COLOR else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let max_ca = tf_max_color_attachments(ctx) as! i32;
    guard drawbuffer >= 0 && drawbuffer < max_ca && values.len >= 4 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if ctx.active_backend == WebGlActiveBackend.SoftwareNull &&
        ctx.bound_draw_fbo == WEBGL_HANDLE_NONE && ctx.draw_buffers[0] == GL_NONE {
        return;
    }
    native_clear_bufferuiv(ctx.native_handle, buffer, drawbuffer, values);
}

fn clear_bufferfi(ctx: WebGlContext&, buffer: u32, drawbuffer: i32, depth: f32, stencil: i32) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard buffer == GL_DEPTH_STENCIL else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard drawbuffer == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_clear_bufferfi(ctx.native_handle, buffer, drawbuffer, depth, stencil);
}

fn invalidate_framebuffer(ctx: WebGlContext&, target: u32, attachments: const u32[:]) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let fbo_h = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    guard tf_validate_invalidate_attachments(ctx, fbo_h == WEBGL_HANDLE_NONE, attachments) else {
        return;
    }
    native_invalidate_framebuffer(ctx.native_handle, target, attachments);
}

fn invalidate_sub_framebuffer(
    ctx:         WebGlContext&,
    target:      u32,
    attachments: const u32[:],
    x:           i32,
    y:           i32,
    width:       i32,
    height:      i32,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard is_valid_fbo_target_for_ctx(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let fbo_h = if target == GL_READ_FRAMEBUFFER { ctx.bound_read_fbo } else { ctx.bound_draw_fbo };
    guard tf_validate_invalidate_attachments(ctx, fbo_h == WEBGL_HANDLE_NONE, attachments) else {
        return;
    }
    native_invalidate_sub_framebuffer(ctx.native_handle, target, attachments, x, y, width, height);
}

fn tf_validate_pack_params(ctx: WebGlContext&, width: i32, height: i32) -> bool {
    if width == 0 || height == 0 {
        return true;
    }
    let eff_row_len: i64 = if ctx.pack_row_length > 0 { ctx.pack_row_length } else { width };
    let skip_px:     i64 = if ctx.pack_skip_pixels > 0 { ctx.pack_skip_pixels } else { 0 };
    guard skip_px + width <= eff_row_len else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn tf_validate_read_pixels_common(
    ctx:        WebGlContext&,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
) -> u64, bool {
    guard width >= 0 && height >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return 0, false;
    }
    let wgl2 = is_webgl2_context(ctx);
    let bpp = tex_bytes_per_pixel(format, pixel_type);
    guard bpp > 0 && tf_is_valid_read_pixels_format(format, wgl2) &&
        tf_is_valid_read_pixels_type(pixel_type, wgl2) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0, false;
    }
    let fb_err = tf_check_read_fb(ctx);
    guard fb_err == GL_NO_ERROR else {
        record_gl_error(ctx, fb_err);
        return 0, false;
    }
    guard tf_validate_pack_params(ctx, width, height) else {
        return 0, false;
    }
    let req_bytes, ok_pack = tf_pack_bytes_2d(ctx, width, height, bpp);
    guard ok_pack else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0, false;
    }
    return req_bytes, true;
}

fn read_pixels(
    ctx:        WebGlContext&,
    x:          i32,
    y:          i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    dst:        u8[:],
) {
    guard context_ready(ctx) else { return; }
    guard ctx.bound_pixel_pack_buffer == WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let req_bytes, ok = tf_validate_read_pixels_common(ctx, width, height, format, pixel_type);
    guard ok else { return; }
    guard (dst.len as u64) >= req_bytes else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if width == 0 || height == 0 {
        return;
    }
    native_read_pixels(ctx.native_handle, x, y, width, height, format, pixel_type, dst);
}

fn read_pixels_pbo(
    ctx:        WebGlContext&,
    x:          i32,
    y:          i32,
    width:      i32,
    height:     i32,
    format:     u32,
    pixel_type: u32,
    pbo_offset: u64,
) {
    guard context_ready(ctx) && tf_require_webgl2(ctx) else { return; }
    guard pbo_offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let pidx, pok = lookup_buffer(ctx, ctx.bound_pixel_pack_buffer);
    guard pok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let req_bytes, ok = tf_validate_read_pixels_common(ctx, width, height, format, pixel_type);
    guard ok else { return; }
    let pbo_len = ctx.buffers[pidx].byte_len;
    guard pbo_offset <= pbo_len && req_bytes <= pbo_len - pbo_offset else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if width == 0 || height == 0 {
        return;
    }
    native_read_pixels_pbo(ctx.native_handle, x, y, width, height, format, pixel_type, pbo_offset);
}
