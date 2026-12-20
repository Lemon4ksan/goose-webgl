// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/bridge_textures_fbo.c - Stage 2 C11 bridge for textures (2D/3D/storage/
// compressed/copy/PBO), samplers, FBO/RBO MSAA/MRT/blit/clearBuffer/invalidate,
// and general readPixels (slice and PBO).

#include "angle_bridge_internal.h"

#define TF_GL_BACK              0x0405u
#define TF_GL_COLOR             0x1800u
#define TF_GL_DEPTH             0x1801u
#define TF_GL_STENCIL           0x1802u
#define TF_GL_RGBA8             0x8058u
#define TF_GL_SRGB8_ALPHA8      0x8C43u
#define TF_GL_SAMPLES           0x80A9u
#define TF_GL_NUM_SAMPLE_COUNTS 0x9380u

int webgl_bridge_textures_fbo_ready(void) {
    return 1;
}

// ============================================================================
// Internal SoftwareNull RGBA helpers
// ============================================================================

static uint8_t tf_clamp_i32_u8(int32_t v) {
    if (v <= 0) {
        return 0u;
    }
    if (v >= 255) {
        return 255u;
    }
    return (uint8_t)v;
}

static uint8_t tf_clamp_u32_u8(uint32_t v) {
    return (v >= 255u) ? 255u : (uint8_t)v;
}

// Invariant(sw_read_fb_resolve): validates bound_read_fbo, attachment index
// COLOR_ATTACHMENT0..15, and backing texture or RBO lookup before returning
// a raw SoftwareNull RGBA pointer and dimensions.
// Cost: out-of-range attachments or missing slots yield null/OOB reads.
static int tf_resolve_read_rgba(
    BridgeCtx      *c,
    const uint8_t **out_rgba,
    uint32_t       *out_w,
    uint32_t       *out_h
) {
    *out_rgba = NULL;
    *out_w = 0;
    *out_h = 0;
    if (c->bound_read_fbo == 0) {
        *out_rgba = c->sw_rgba;
        *out_w = c->width;
        *out_h = c->height;
        return 1;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_read_fbo);
    if (!fb) {
        return 0;
    }
    if (fb->read_buffer < WEBGL_GL_COLOR_ATTACHMENT0 ||
        fb->read_buffer > WEBGL_GL_COLOR_ATTACHMENT15) {
        return 0;
    }
    uint32_t ci = fb->read_buffer - WEBGL_GL_COLOR_ATTACHMENT0;
    if (fb->color_attachments[ci] == 0) {
        return 0;
    }
    if (!fb->color_is_rbo[ci]) {
        SwTexture *t = webgl_internal_sw_find_texture(c, fb->color_attachments[ci]);
        if (!t) {
            return 0;
        }
        *out_rgba = t->rgba;
        *out_w = t->width;
        *out_h = t->height;
        return 1;
    }
    SwRbo *r = webgl_internal_sw_find_rbo(c, fb->color_attachments[ci]);
    if (!r) {
        return 0;
    }
    *out_w = r->width;
    *out_h = r->height;
    return 1;
}

static void tf_sw_copy_from_read_fb(
    BridgeCtx *c,
    uint8_t   *dst_rgba,
    uint32_t   dst_w,
    uint32_t   dst_h,
    int32_t    xoff,
    int32_t    yoff,
    int32_t    src_x,
    int32_t    src_y,
    int32_t    width,
    int32_t    height
) {
    if (!dst_rgba || width <= 0 || height <= 0 || xoff < 0 || yoff < 0) {
        return;
    }
    if ((uint64_t)xoff + (uint64_t)width > (uint64_t)dst_w ||
        (uint64_t)yoff + (uint64_t)height > (uint64_t)dst_h) {
        return;
    }
    const uint8_t *src_rgba = NULL;
    uint32_t src_w = 0;
    uint32_t src_h = 0;
    int has_src = tf_resolve_read_rgba(c, &src_rgba, &src_w, &src_h);

    for (int32_t row = 0; row < height; row++) {
        int64_t sy = (int64_t)src_y + (int64_t)row;
        size_t dst_row_off = (size_t)(yoff + row) * (size_t)dst_w * 4u;
        for (int32_t col = 0; col < width; col++) {
            int64_t sx = (int64_t)src_x + (int64_t)col;
            size_t dp = dst_row_off + (size_t)(xoff + col) * 4u;
            if (has_src && src_rgba && sx >= 0 && sy >= 0 &&
                sx < (int64_t)src_w && sy < (int64_t)src_h) {
                size_t sp = ((size_t)sy * (size_t)src_w + (size_t)sx) * 4u;
                dst_rgba[dp + 0] = src_rgba[sp + 0];
                dst_rgba[dp + 1] = src_rgba[sp + 1];
                dst_rgba[dp + 2] = src_rgba[sp + 2];
                dst_rgba[dp + 3] = src_rgba[sp + 3];
            } else {
                dst_rgba[dp + 0] = 0u;
                dst_rgba[dp + 1] = 0u;
                dst_rgba[dp + 2] = 0u;
                dst_rgba[dp + 3] = 0u;
            }
        }
    }
}

static void tf_sw_alloc_rgba(SwTexture *t, uint32_t width, uint32_t height) {
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
    if (width == 0 || height == 0) {
        return;
    }
    size_t rb = 0;
    if (webgl_internal_calc_rgba_bytes(width, height, &rb)) {
        t->rgba = (uint8_t *)calloc(1, rb);
        if (t->rgba) {
            t->rgba_bytes = rb;
        }
    }
}

static void tf_sw_clear_rgba_color(
    BridgeCtx *c,
    uint8_t   *buf,
    uint32_t   w,
    uint32_t   h,
    uint8_t    r8,
    uint8_t    g8,
    uint8_t    b8,
    uint8_t    a8
) {
    if (!buf || w == 0 || h == 0) {
        return;
    }
    int64_t x0 = 0;
    int64_t y0 = 0;
    int64_t x1 = (int64_t)w;
    int64_t y1 = (int64_t)h;
    if (c->scissor_enabled) {
        int64_t sx0 = (int64_t)c->scissor_x;
        int64_t sy0 = (int64_t)c->scissor_y;
        int64_t sx1 = sx0 + (int64_t)c->scissor_w;
        int64_t sy1 = sy0 + (int64_t)c->scissor_h;
        if (sx0 > x0) { x0 = sx0; }
        if (sy0 > y0) { y0 = sy0; }
        if (sx1 < x1) { x1 = sx1; }
        if (sy1 < y1) { y1 = sy1; }
    }
    if (x0 >= x1 || y0 >= y1) {
        return;
    }
    int mr = c->color_mask[0];
    int mg = c->color_mask[1];
    int mb = c->color_mask[2];
    int ma = c->color_mask[3];
    for (int64_t y = y0; y < y1; y++) {
        size_t row_off = (size_t)y * (size_t)w * 4u;
        for (int64_t x = x0; x < x1; x++) {
            size_t px = row_off + (size_t)x * 4u;
            if (mr) { buf[px + 0] = r8; }
            if (mg) { buf[px + 1] = g8; }
            if (mb) { buf[px + 2] = b8; }
            if (ma) { buf[px + 3] = a8; }
        }
    }
}

static void tf_sw_clear_drawbuffer_rgba(
    BridgeCtx *c,
    int32_t    drawbuffer,
    uint8_t    r8,
    uint8_t    g8,
    uint8_t    b8,
    uint8_t    a8
) {
    if (c->bound_draw_fbo == 0) {
        if (drawbuffer == 0) {
            tf_sw_clear_rgba_color(c, c->sw_rgba, c->width, c->height, r8, g8, b8, a8);
        }
        return;
    }
    if (drawbuffer < 0 || drawbuffer >= 16) {
        return;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_draw_fbo);
    if (!fb) {
        return;
    }
    uint32_t db = fb->draw_buffers[drawbuffer];
    if (db < WEBGL_GL_COLOR_ATTACHMENT0 || db > WEBGL_GL_COLOR_ATTACHMENT15) {
        return;
    }
    uint32_t ci = db - WEBGL_GL_COLOR_ATTACHMENT0;
    if (fb->color_attachments[ci] != 0 && !fb->color_is_rbo[ci]) {
        SwTexture *t = webgl_internal_sw_find_texture(c, fb->color_attachments[ci]);
        if (t && t->rgba) {
            tf_sw_clear_rgba_color(c, t->rgba, t->width, t->height, r8, g8, b8, a8);
        }
    }
}

// Defense(sw_subrect_bounds): widens xoff/yoff/width/height to uint64_t and
// verifies destination rect and packed src_len before memcpy into texture RGBA.
// Cost: negative offsets or 32-bit sum wrap overwrite adjacent heap memory.
static void tf_sw_upload_rgba_subrect(
    SwTexture     *t,
    int32_t        xoff,
    int32_t        yoff,
    int32_t        width,
    int32_t        height,
    const uint8_t *src,
    size_t         src_len
) {
    if (!t || !t->rgba || !src || xoff < 0 || yoff < 0 || width <= 0 || height <= 0) {
        return;
    }
    if ((uint64_t)xoff + (uint64_t)width > (uint64_t)t->width ||
        (uint64_t)yoff + (uint64_t)height > (uint64_t)t->height) {
        return;
    }
    size_t row_bytes = (size_t)width * 4u;
    if ((uint64_t)src_len < (uint64_t)row_bytes * (uint64_t)height) {
        return;
    }
    for (int32_t row = 0; row < height; row++) {
        size_t dst_off = ((size_t)(yoff + row) * (size_t)t->width + (size_t)xoff) * 4u;
        size_t src_off = (size_t)row * row_bytes;
        memcpy(t->rgba + dst_off, src + src_off, row_bytes);
    }
}

static void tf_sw_copy_unpacked_rgba_slice0(
    const BridgeCtx *c,
    uint8_t         *dst_rgba,
    uint32_t         dst_w,
    int32_t          xoffset,
    int32_t          yoffset,
    int32_t          width,
    int32_t          height,
    const uint8_t   *src,
    size_t           src_len,
    int              src_tight
) {
    if (!dst_rgba || !src || width <= 0 || height <= 0 || xoffset < 0 || yoffset < 0) {
        return;
    }
    uint64_t row_raw = (uint64_t)(uint32_t)width * 4u;
    uint64_t row_stride = row_raw;
    uint64_t base_off = 0u;
    if (!src_tight) {
        uint64_t align = (c->unpack_alignment == 1 || c->unpack_alignment == 2 ||
                          c->unpack_alignment == 4 || c->unpack_alignment == 8)
            ? (uint64_t)(uint32_t)c->unpack_alignment : 4u;
        uint64_t row_pixels = (c->unpack_row_length > 0)
            ? (uint64_t)(uint32_t)c->unpack_row_length : (uint64_t)(uint32_t)width;
        uint64_t img_height = (c->unpack_image_height > 0)
            ? (uint64_t)(uint32_t)c->unpack_image_height : (uint64_t)(uint32_t)height;
        uint64_t skip_px = (c->unpack_skip_pixels > 0) ? (uint64_t)(uint32_t)c->unpack_skip_pixels : 0u;
        uint64_t skip_rows = (c->unpack_skip_rows > 0) ? (uint64_t)(uint32_t)c->unpack_skip_rows : 0u;
        uint64_t skip_imgs = (c->unpack_skip_images > 0) ? (uint64_t)(uint32_t)c->unpack_skip_images : 0u;
        if (row_pixels > (uint64_t)src_len / 4u) {
            return;
        }
        uint64_t row_unaligned = row_pixels * 4u;
        if (row_unaligned > UINT64_MAX - align) {
            return;
        }
        row_stride = ((row_unaligned + align - 1u) / align) * align;
        if (row_stride == 0 || img_height > UINT64_MAX / row_stride) {
            return;
        }
        uint64_t slice_stride = img_height * row_stride;
        if (skip_rows > (uint64_t)src_len / row_stride || skip_px > (uint64_t)src_len / 4u ||
            (skip_imgs > 0 && (slice_stride == 0 || skip_imgs > (uint64_t)src_len / slice_stride))) {
            return;
        }
        uint64_t skip_imgs_bytes = skip_imgs * slice_stride;
        uint64_t skip_rows_bytes = skip_rows * row_stride;
        uint64_t skip_px_bytes = skip_px * 4u;
        if (skip_imgs_bytes > (uint64_t)src_len ||
            skip_rows_bytes > (uint64_t)src_len - skip_imgs_bytes ||
            skip_px_bytes > (uint64_t)src_len - skip_imgs_bytes - skip_rows_bytes) {
            return;
        }
        base_off = skip_imgs_bytes + skip_rows_bytes + skip_px_bytes;
    }
    uint64_t rem = (uint64_t)src_len - base_off;
    if (height > 1 && (uint64_t)(uint32_t)(height - 1) > rem / row_stride) {
        return;
    }
    uint64_t last_y_off = (uint64_t)(uint32_t)(height - 1) * row_stride;
    if (last_y_off > rem || row_raw > rem - last_y_off) {
        return;
    }
    for (int32_t row = 0; row < height; row++) {
        size_t dst_off = ((size_t)(yoffset + row) * (size_t)dst_w + (size_t)xoffset) * 4u;
        size_t src_off = (size_t)(base_off + (uint64_t)(uint32_t)row * row_stride);
        memcpy(dst_rgba + dst_off, src + src_off, (size_t)row_raw);
    }
}

static void tf_force_opaque_pack_rgba(
    const BridgeCtx *c,
    int32_t          x,
    int32_t          y,
    int32_t          width,
    int32_t          height,
    uint8_t         *dst,
    size_t           dst_len
) {
    if (!c || !dst || width <= 0 || height <= 0) {
        return;
    }
    uint64_t align = (c->pack_alignment > 0) ? (uint64_t)(uint32_t)c->pack_alignment : 4u;
    uint64_t row_pixels = (c->pack_row_length > 0)
        ? (uint64_t)(uint32_t)c->pack_row_length : (uint64_t)(uint32_t)width;
    uint64_t row_raw = (uint64_t)(uint32_t)width * 4u;
    if (row_pixels > (uint64_t)dst_len / 4u) {
        return;
    }
    uint64_t row_unaligned = row_pixels * 4u;
    if (row_unaligned > UINT64_MAX - align) {
        return;
    }
    uint64_t row_stride = ((row_unaligned + align - 1u) / align) * align;
    if (row_stride == 0) {
        return;
    }
    uint64_t skip_rows = (c->pack_skip_rows > 0) ? (uint64_t)(uint32_t)c->pack_skip_rows : 0u;
    uint64_t skip_px = (c->pack_skip_pixels > 0) ? (uint64_t)(uint32_t)c->pack_skip_pixels : 0u;
    if (skip_rows > (uint64_t)dst_len / row_stride || skip_px > (uint64_t)dst_len / 4u) {
        return;
    }
    uint64_t skip_rows_bytes = skip_rows * row_stride;
    uint64_t skip_px_bytes = skip_px * 4u;
    if (skip_rows_bytes > (uint64_t)dst_len || skip_px_bytes > (uint64_t)dst_len - skip_rows_bytes) {
        return;
    }
    uint64_t start_off = skip_rows_bytes + skip_px_bytes;
    uint64_t rem = (uint64_t)dst_len - start_off;
    if (height > 1 && (uint64_t)(uint32_t)(height - 1) > rem / row_stride) {
        return;
    }
    uint64_t last_y_off = (uint64_t)(uint32_t)(height - 1) * row_stride;
    if (last_y_off > rem || row_raw > rem - last_y_off) {
        return;
    }
    for (int32_t row = 0; row < height; row++) {
        int64_t sy = (int64_t)y + (int64_t)row;
        if (sy < 0 || sy >= (int64_t)c->height) {
            continue;
        }
        uint8_t *dst_row = dst + (size_t)(start_off + (uint64_t)(uint32_t)row * row_stride);
        for (int32_t col = 0; col < width; col++) {
            int64_t sx = (int64_t)x + (int64_t)col;
            if (sx < 0 || sx >= (int64_t)c->width) {
                continue;
            }
            dst_row[(size_t)col * 4u + 3u] = 255u;
        }
    }
}

static uint32_t tf_translate_default_fbo_inval_att(uint32_t att) {
    if (att == TF_GL_COLOR) { return WEBGL_GL_COLOR_ATTACHMENT0; }
    if (att == TF_GL_DEPTH) { return WEBGL_GL_DEPTH_ATTACHMENT; }
    if (att == TF_GL_STENCIL) { return WEBGL_GL_STENCIL_ATTACHMENT; }
    return att;
}

// ============================================================================
// 1. Textures (WebGL 1.0 + 2.0 + PBO)
// ============================================================================

void webgl_bridge_tex_parameterf(uint32_t handle, uint32_t target, uint32_t pname, float param) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glTexParameterf(target, pname, param);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t) {
        return;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_LOD) { t->min_lod = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_LOD) { t->max_lod = param; }
    else if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { t->min_filter = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { t->mag_filter = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_S) { t->wrap_s = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_T) { t->wrap_t = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_R) { t->wrap_r = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_BASE_LEVEL) { t->base_level = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_LEVEL) { t->max_level = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { t->compare_mode = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { t->compare_func = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT) { t->max_anisotropy = param; }
}

void webgl_bridge_copy_tex_image_2d(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    uint32_t internal_format,
    int32_t  x,
    int32_t  y,
    int32_t  width,
    int32_t  height,
    int32_t  border
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->bound_read_fbo == 0) {
            webgl_internal_resolve_default_fbo(c);
        }
        c->gl.glCopyTexImage2D(target, level, internal_format, x, y, width, height, border);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->internal_format = internal_format;
    tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
    if (t->rgba) {
        tf_sw_copy_from_read_fb(c, t->rgba, t->width, t->height, 0, 0, x, y, width, height);
    }
}

void webgl_bridge_copy_tex_sub_image_2d(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  x,
    int32_t  y,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->bound_read_fbo == 0) {
            webgl_internal_resolve_default_fbo(c);
        }
        c->gl.glCopyTexSubImage2D(target, level, xoffset, yoffset, x, y, width, height);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || !t->rgba || level != 0) {
        return;
    }
    tf_sw_copy_from_read_fb(c, t->rgba, t->width, t->height, xoffset, yoffset, x, y, width, height);
}

void webgl_bridge_copy_tex_sub_image_3d(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  zoffset,
    int32_t  x,
    int32_t  y,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glCopyTexSubImage3D) {
            if (c->bound_read_fbo == 0) {
                webgl_internal_resolve_default_fbo(c);
            }
            c->gl.glCopyTexSubImage3D(target, level, xoffset, yoffset, zoffset, x, y, width, height);
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || !t->rgba || level != 0 || zoffset != 0) {
        return;
    }
    tf_sw_copy_from_read_fb(c, t->rgba, t->width, t->height, xoffset, yoffset, x, y, width, height);
}

void webgl_bridge_compressed_tex_image_2d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    uint32_t     internal_format,
    int32_t      width,
    int32_t      height,
    int32_t      border,
    WebGlBytesRo data
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const void *ptr = data.len > 0 ? (const void *)data.data : NULL;
        c->gl.glCompressedTexImage2D(
            target, level, internal_format, width, height, border, (WebGlSizei)data.len, ptr
        );
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
}

void webgl_bridge_compressed_tex_sub_image_2d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    int32_t      xoffset,
    int32_t      yoffset,
    int32_t      width,
    int32_t      height,
    uint32_t     format,
    WebGlBytesRo data
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const void *ptr = data.len > 0 ? (const void *)data.data : NULL;
        c->gl.glCompressedTexSubImage2D(
            target, level, xoffset, yoffset, width, height, format, (WebGlSizei)data.len, ptr
        );
    }
}

void webgl_bridge_compressed_tex_image_3d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    uint32_t     internal_format,
    int32_t      width,
    int32_t      height,
    int32_t      depth,
    int32_t      border,
    WebGlBytesRo data
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glCompressedTexImage3D) {
            const void *ptr = data.len > 0 ? (const void *)data.data : NULL;
            c->gl.glCompressedTexImage3D(
                target, level, internal_format, width, height, depth, border, (WebGlSizei)data.len, ptr
            );
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0 || depth < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = (uint32_t)depth;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
}

void webgl_bridge_compressed_tex_sub_image_3d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    int32_t      xoffset,
    int32_t      yoffset,
    int32_t      zoffset,
    int32_t      width,
    int32_t      height,
    int32_t      depth,
    uint32_t     format,
    WebGlBytesRo data
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glCompressedTexSubImage3D) {
        const void *ptr = data.len > 0 ? (const void *)data.data : NULL;
        c->gl.glCompressedTexSubImage3D(
            target, level, xoffset, yoffset, zoffset, width, height, depth, format,
            (WebGlSizei)data.len, ptr
        );
    }
}

void webgl_bridge_tex_storage_2d(
    uint32_t handle,
    uint32_t target,
    int32_t  levels,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glTexStorage2D) {
            c->gl.glTexStorage2D(target, levels, internal_format, width, height);
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || width <= 0 || height <= 0 || levels <= 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = 1u;
    t->internal_format = internal_format;
    t->immutable = 1;
    t->levels = (uint32_t)levels;
    if (internal_format == TF_GL_RGBA8 || internal_format == TF_GL_SRGB8_ALPHA8) {
        tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
    } else {
        free(t->rgba);
        t->rgba = NULL;
        t->rgba_bytes = 0;
    }
}

void webgl_bridge_tex_storage_3d(
    uint32_t handle,
    uint32_t target,
    int32_t  levels,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height,
    int32_t  depth
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glTexStorage3D) {
            c->gl.glTexStorage3D(target, levels, internal_format, width, height, depth);
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || width <= 0 || height <= 0 || depth <= 0 || levels <= 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = (uint32_t)depth;
    t->internal_format = internal_format;
    t->immutable = 1;
    t->levels = (uint32_t)levels;
    if (internal_format == TF_GL_RGBA8 || internal_format == TF_GL_SRGB8_ALPHA8) {
        tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
    } else {
        free(t->rgba);
        t->rgba = NULL;
        t->rgba_bytes = 0;
    }
}

static void tf_angle_tex_image_3d_zero(
    BridgeCtx *c,
    uint32_t   target,
    int32_t    level,
    uint32_t   internal_format,
    int32_t    width,
    int32_t    height,
    int32_t    depth,
    int32_t    border,
    uint32_t   format,
    uint32_t   pixel_type
) {
    size_t bpp = webgl_internal_tex_bpp(format, pixel_type);
    size_t align = (c->unpack_alignment > 0) ? (size_t)c->unpack_alignment : 4u;
    uint64_t row_raw = (uint64_t)(uint32_t)width * (uint64_t)(bpp > 0 ? bpp : 4u);
    uint64_t row_stride = ((row_raw + align - 1u) / align) * align;
    uint64_t slice_bytes = row_stride * (uint64_t)(uint32_t)height;
    uint64_t total = (slice_bytes <= WEBGL_MAX_FB_BYTES) ? slice_bytes * (uint64_t)(uint32_t)depth : 0;
    uint8_t *zeros = (total > 0 && total <= WEBGL_MAX_FB_BYTES) ? (uint8_t *)calloc(1, (size_t)total) : NULL;
    int reset_unpack = (c->unpack_row_length != 0 || c->unpack_skip_pixels != 0 ||
                        c->unpack_skip_rows != 0 || c->unpack_image_height != 0 ||
                        c->unpack_skip_images != 0);
    if (reset_unpack) {
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, 0);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, 0);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, 0);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_IMAGE_HEIGHT, 0);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_IMAGES, 0);
    }
    c->gl.glTexImage3D(
        target, level, (WebGlInt)internal_format, width, height, depth, border, format, pixel_type, zeros
    );
    if (reset_unpack) {
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, c->unpack_row_length);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, c->unpack_skip_pixels);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, c->unpack_skip_rows);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_IMAGE_HEIGHT, c->unpack_image_height);
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_IMAGES, c->unpack_skip_images);
    }
    free(zeros);
}

void webgl_bridge_tex_image_3d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    uint32_t     internal_format,
    int32_t      width,
    int32_t      height,
    int32_t      depth,
    int32_t      border,
    uint32_t     format,
    uint32_t     pixel_type,
    WebGlBytesRo pixels
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(pixels)) {
        return;
    }
    int allocated = 0;
    uint8_t *transformed = NULL;
    if (pixels.len > 0 && width > 0 && height > 0 && depth > 0 && c->bound_pixel_unpack_buf == 0) {
        transformed = webgl_internal_prepare_unpack_pixels_ex(
            c, (uint32_t)width, (uint32_t)height, (uint32_t)depth, format, pixel_type,
            pixels.data, (size_t)pixels.len, 1, &allocated
        );
    }
    const uint8_t *src_ptr = transformed ? transformed : pixels.data;

    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glTexImage3D) {
            if (allocated) { free(transformed); }
            return;
        }
        if (pixels.len > 0 || width <= 0 || height <= 0 || depth <= 0 || c->bound_pixel_unpack_buf != 0) {
            const void *ptr = pixels.len > 0 ? (const void *)src_ptr : NULL;
            if (transformed) {
                webgl_internal_push_tight_unpack(c, 1);
            }
            c->gl.glTexImage3D(
                target, level, (WebGlInt)internal_format, width, height, depth, border, format, pixel_type, ptr
            );
            if (transformed) {
                webgl_internal_pop_tight_unpack(c, 1);
            }
            if (allocated) { free(transformed); }
            return;
        }
        tf_angle_tex_image_3d_zero(c, target, level, internal_format, width, height, depth, border, format, pixel_type);
        if (allocated) { free(transformed); }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0 || depth < 0) {
        if (allocated) { free(transformed); }
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = (uint32_t)depth;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
    if (format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE &&
        width > 0 && height > 0 && depth > 0) {
        tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
        if (t->rgba && pixels.len > 0 && src_ptr) {
            size_t avail_len = transformed ? t->rgba_bytes : (size_t)pixels.len;
            tf_sw_copy_unpacked_rgba_slice0(
                c, t->rgba, t->width, 0, 0, width, height, src_ptr, avail_len, transformed ? 1 : 0
            );
        }
    }
    if (allocated) { free(transformed); }
}

void webgl_bridge_tex_sub_image_3d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    int32_t      xoffset,
    int32_t      yoffset,
    int32_t      zoffset,
    int32_t      width,
    int32_t      height,
    int32_t      depth,
    uint32_t     format,
    uint32_t     pixel_type,
    WebGlBytesRo pixels
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(pixels) || pixels.len == 0) {
        return;
    }
    int allocated = 0;
    uint8_t *transformed = NULL;
    if (width > 0 && height > 0 && depth > 0 && c->bound_pixel_unpack_buf == 0) {
        transformed = webgl_internal_prepare_unpack_pixels_ex(
            c, (uint32_t)width, (uint32_t)height, (uint32_t)depth, format, pixel_type,
            pixels.data, (size_t)pixels.len, 1, &allocated
        );
    }
    const uint8_t *src_ptr = transformed ? transformed : pixels.data;

    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glTexSubImage3D) {
            if (transformed) {
                webgl_internal_push_tight_unpack(c, 1);
            }
            c->gl.glTexSubImage3D(
                target, level, xoffset, yoffset, zoffset, width, height, depth,
                format, pixel_type, src_ptr
            );
            if (transformed) {
                webgl_internal_pop_tight_unpack(c, 1);
            }
        }
        if (allocated) { free(transformed); }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || !t->rgba || level != 0 || zoffset != 0 || depth <= 0 ||
        format != WEBGL_GL_RGBA || pixel_type != WEBGL_GL_UNSIGNED_BYTE) {
        if (allocated) { free(transformed); }
        return;
    }
    if (xoffset >= 0 && yoffset >= 0 && width > 0 && height > 0 &&
        (uint64_t)xoffset + (uint64_t)width <= (uint64_t)t->width &&
        (uint64_t)yoffset + (uint64_t)height <= (uint64_t)t->height) {
        size_t avail_len = transformed
            ? ((size_t)(uint32_t)width * (size_t)(uint32_t)height * 4u)
            : (size_t)pixels.len;
        tf_sw_copy_unpacked_rgba_slice0(
            c, t->rgba, t->width, xoffset, yoffset, width, height, src_ptr, avail_len, transformed ? 1 : 0
        );
    }
    if (allocated) { free(transformed); }
}

// ---- PBO-offset texture uploads (WebGL 2.0) --------------------------------

void webgl_bridge_tex_image_2d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height,
    int32_t  border,
    uint32_t format,
    uint32_t pixel_type,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const void *ptr = (const void *)(uintptr_t)pbo_offset;
        c->gl.glTexImage2D(target, level, (WebGlInt)internal_format, width, height, border, format, pixel_type, ptr);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
    if (format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE && width > 0 && height > 0) {
        tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
        SwBuffer *pbo = webgl_internal_sw_bound_buffer(c, WEBGL_GL_PIXEL_UNPACK_BUFFER);
        if (t->rgba && pbo && pbo->data && pbo_offset <= pbo->byte_len &&
            t->rgba_bytes <= pbo->byte_len - (size_t)pbo_offset) {
            memcpy(t->rgba, pbo->data + (size_t)pbo_offset, t->rgba_bytes);
        }
    }
}

void webgl_bridge_tex_sub_image_2d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  width,
    int32_t  height,
    uint32_t format,
    uint32_t pixel_type,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const void *ptr = (const void *)(uintptr_t)pbo_offset;
        c->gl.glTexSubImage2D(target, level, xoffset, yoffset, width, height, format, pixel_type, ptr);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    SwBuffer *pbo = webgl_internal_sw_bound_buffer(c, WEBGL_GL_PIXEL_UNPACK_BUFFER);
    if (!t || !t->rgba || !pbo || !pbo->data || level != 0 ||
        format != WEBGL_GL_RGBA || pixel_type != WEBGL_GL_UNSIGNED_BYTE ||
        pbo_offset > pbo->byte_len) {
        return;
    }
    tf_sw_upload_rgba_subrect(
        t, xoffset, yoffset, width, height,
        pbo->data + (size_t)pbo_offset, pbo->byte_len - (size_t)pbo_offset
    );
}

void webgl_bridge_tex_image_3d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height,
    int32_t  depth,
    int32_t  border,
    uint32_t format,
    uint32_t pixel_type,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glTexImage3D) {
            const void *ptr = (const void *)(uintptr_t)pbo_offset;
            c->gl.glTexImage3D(
                target, level, (WebGlInt)internal_format, width, height, depth, border, format, pixel_type, ptr
            );
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0 || depth < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = (uint32_t)depth;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
    if (format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE &&
        width > 0 && height > 0 && depth > 0) {
        tf_sw_alloc_rgba(t, (uint32_t)width, (uint32_t)height);
        SwBuffer *pbo = webgl_internal_sw_bound_buffer(c, WEBGL_GL_PIXEL_UNPACK_BUFFER);
        if (t->rgba && pbo && pbo->data && pbo_offset <= pbo->byte_len &&
            t->rgba_bytes <= pbo->byte_len - (size_t)pbo_offset) {
            memcpy(t->rgba, pbo->data + (size_t)pbo_offset, t->rgba_bytes);
        }
    }
}

void webgl_bridge_tex_sub_image_3d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  zoffset,
    int32_t  width,
    int32_t  height,
    int32_t  depth,
    uint32_t format,
    uint32_t pixel_type,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glTexSubImage3D) {
            const void *ptr = (const void *)(uintptr_t)pbo_offset;
            c->gl.glTexSubImage3D(
                target, level, xoffset, yoffset, zoffset, width, height, depth, format, pixel_type, ptr
            );
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    SwBuffer *pbo = webgl_internal_sw_bound_buffer(c, WEBGL_GL_PIXEL_UNPACK_BUFFER);
    if (!t || !t->rgba || !pbo || !pbo->data || level != 0 || zoffset != 0 || depth <= 0 ||
        format != WEBGL_GL_RGBA || pixel_type != WEBGL_GL_UNSIGNED_BYTE ||
        pbo_offset > pbo->byte_len) {
        return;
    }
    tf_sw_upload_rgba_subrect(
        t, xoffset, yoffset, width, height,
        pbo->data + (size_t)pbo_offset, pbo->byte_len - (size_t)pbo_offset
    );
}

void webgl_bridge_compressed_tex_image_2d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height,
    int32_t  border,
    int32_t  image_size,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const void *ptr = (const void *)(uintptr_t)pbo_offset;
        c->gl.glCompressedTexImage2D(
            target, level, internal_format, width, height, border, (WebGlSizei)image_size, ptr
        );
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
}

void webgl_bridge_compressed_tex_sub_image_2d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  width,
    int32_t  height,
    uint32_t format,
    int32_t  image_size,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)pbo_offset;
    c->gl.glCompressedTexSubImage2D(
        target, level, xoffset, yoffset, width, height, format, (WebGlSizei)image_size, ptr
    );
}

void webgl_bridge_compressed_tex_image_3d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height,
    int32_t  depth,
    int32_t  border,
    int32_t  image_size,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glCompressedTexImage3D) {
            const void *ptr = (const void *)(uintptr_t)pbo_offset;
            c->gl.glCompressedTexImage3D(
                target, level, internal_format, width, height, depth, border, (WebGlSizei)image_size, ptr
            );
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0 || depth < 0) {
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->depth = (uint32_t)depth;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
}

void webgl_bridge_compressed_tex_sub_image_3d_pbo(
    uint32_t handle,
    uint32_t target,
    int32_t  level,
    int32_t  xoffset,
    int32_t  yoffset,
    int32_t  zoffset,
    int32_t  width,
    int32_t  height,
    int32_t  depth,
    uint32_t format,
    int32_t  image_size,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glCompressedTexSubImage3D) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)pbo_offset;
    c->gl.glCompressedTexSubImage3D(
        target, level, xoffset, yoffset, zoffset, width, height, depth, format,
        (WebGlSizei)image_size, ptr
    );
}

// ============================================================================
// 2. Samplers (WebGL 2.0)
// ============================================================================

int32_t webgl_bridge_is_sampler(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glIsSampler) {
            return 0;
        }
        return c->gl.glIsSampler(id) ? 1 : 0;
    }
    return webgl_internal_sw_find_sampler(c, id) ? 1 : 0;
}

void webgl_bridge_sampler_parameteri(uint32_t handle, uint32_t id, uint32_t pname, int32_t param) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT && c->gl.glSamplerParameterf) {
            c->gl.glSamplerParameterf(id, pname, (float)param);
        } else if (c->gl.glSamplerParameteri) {
            c->gl.glSamplerParameteri(id, pname, param);
        }
        return;
    }
    SwSampler *s = webgl_internal_sw_find_sampler(c, id);
    if (!s) {
        return;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { s->min_filter = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { s->mag_filter = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_S) { s->wrap_s = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_T) { s->wrap_t = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_R) { s->wrap_r = param; }
    else if (pname == WEBGL_GL_TEXTURE_MIN_LOD) { s->min_lod = (float)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_LOD) { s->max_lod = (float)param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { s->compare_mode = param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { s->compare_func = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT) { s->max_anisotropy = (float)param; }
}

void webgl_bridge_sampler_parameterf(uint32_t handle, uint32_t id, uint32_t pname, float param) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glSamplerParameterf) {
            c->gl.glSamplerParameterf(id, pname, param);
        }
        return;
    }
    SwSampler *s = webgl_internal_sw_find_sampler(c, id);
    if (!s) {
        return;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_LOD) { s->min_lod = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_LOD) { s->max_lod = param; }
    else if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { s->min_filter = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { s->mag_filter = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_S) { s->wrap_s = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_T) { s->wrap_t = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_R) { s->wrap_r = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { s->compare_mode = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { s->compare_func = (int32_t)param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT) { s->max_anisotropy = param; }
}

int32_t webgl_bridge_get_sampler_parameter_i32(uint32_t handle, uint32_t id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT && c->gl.glGetSamplerParameterfv) {
            WebGlFloat fout = 1.0f;
            c->gl.glGetSamplerParameterfv(id, pname, &fout);
            return (int32_t)fout;
        }
        if (!c->gl.glGetSamplerParameteriv) {
            return 0;
        }
        WebGlInt out = 0;
        c->gl.glGetSamplerParameteriv(id, pname, &out);
        return out;
    }
    SwSampler *s = webgl_internal_sw_find_sampler(c, id);
    if (!s) {
        return 0;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { return s->min_filter; }
    if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { return s->mag_filter; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_S) { return s->wrap_s; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_T) { return s->wrap_t; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_R) { return s->wrap_r; }
    if (pname == WEBGL_GL_TEXTURE_MIN_LOD) { return (int32_t)s->min_lod; }
    if (pname == WEBGL_GL_TEXTURE_MAX_LOD) { return (int32_t)s->max_lod; }
    if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { return s->compare_mode; }
    if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { return s->compare_func; }
    if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT) { return (int32_t)s->max_anisotropy; }
    return 0;
}

float webgl_bridge_get_sampler_parameter_f32(uint32_t handle, uint32_t id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0.0f;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetSamplerParameterfv) {
            return 0.0f;
        }
        WebGlFloat out = 0.0f;
        c->gl.glGetSamplerParameterfv(id, pname, &out);
        return out;
    }
    SwSampler *s = webgl_internal_sw_find_sampler(c, id);
    if (!s) {
        return 0.0f;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_LOD) { return s->min_lod; }
    if (pname == WEBGL_GL_TEXTURE_MAX_LOD) { return s->max_lod; }
    if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { return (float)s->min_filter; }
    if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { return (float)s->mag_filter; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_S) { return (float)s->wrap_s; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_T) { return (float)s->wrap_t; }
    if (pname == WEBGL_GL_TEXTURE_WRAP_R) { return (float)s->wrap_r; }
    if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { return (float)s->compare_mode; }
    if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { return (float)s->compare_func; }
    if (pname == WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT) { return s->max_anisotropy; }
    return 0.0f;
}

// ============================================================================
// 3. FBO / RBO / MSAA / MRT / Blit / ClearBuffer / Invalidate / ReadPixels
// ============================================================================

void webgl_bridge_renderbuffer_storage_multisample(
    uint32_t handle,
    uint32_t target,
    int32_t  samples,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glRenderbufferStorageMultisample) {
            c->gl.glRenderbufferStorageMultisample(target, samples, internal_format, width, height);
        }
        return;
    }
    SwRbo *r = webgl_internal_sw_find_rbo(c, c->bound_rbo);
    if (r && width >= 0 && height >= 0 && samples >= 0) {
        r->internal_format = internal_format;
        r->width = (uint32_t)width;
        r->height = (uint32_t)height;
        r->samples = (uint32_t)samples;
    }
}

int32_t webgl_bridge_get_internalformat_parameter(
    uint32_t    handle,
    uint32_t    target,
    uint32_t    internal_format,
    uint32_t    pname,
    WebGlIntsRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_ints_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetInternalformativ) {
            return 0;
        }
        if (pname == TF_GL_NUM_SAMPLE_COUNTS) {
            WebGlInt num = 0;
            c->gl.glGetInternalformativ(target, internal_format, TF_GL_NUM_SAMPLE_COUNTS, 1, &num);
            dst.data[0] = num;
            return 1;
        }
        WebGlInt num = 0;
        c->gl.glGetInternalformativ(target, internal_format, TF_GL_NUM_SAMPLE_COUNTS, 1, &num);
        if (num <= 0) {
            return 0;
        }
        int32_t n = (dst.len < (int64_t)num) ? (int32_t)dst.len : num;
        c->gl.glGetInternalformativ(target, internal_format, pname, n, dst.data);
        return n;
    }
    if (pname == TF_GL_NUM_SAMPLE_COUNTS) {
        dst.data[0] = 3;
        return 1;
    }
    static const int32_t sw_samples[3] = { 4, 2, 1 };
    int32_t n = (dst.len < 3) ? (int32_t)dst.len : 3;
    for (int32_t i = 0; i < n; i++) {
        dst.data[i] = sw_samples[i];
    }
    return n;
}

void webgl_bridge_framebuffer_texture_layer(
    uint32_t handle,
    uint32_t target,
    uint32_t attachment,
    uint32_t tex_id,
    int32_t  level,
    int32_t  layer
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glFramebufferTextureLayer) {
            c->gl.glFramebufferTextureLayer(target, attachment, tex_id, level, layer);
        }
        return;
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    SwFbo *fb = webgl_internal_sw_find_fbo(c, fbo_id);
    if (!fb) {
        return;
    }
    if (attachment >= WEBGL_GL_COLOR_ATTACHMENT0 && attachment <= WEBGL_GL_COLOR_ATTACHMENT15) {
        uint32_t ci = attachment - WEBGL_GL_COLOR_ATTACHMENT0;
        fb->color_attachments[ci] = tex_id;
        fb->color_is_rbo[ci] = 0;
    } else if (attachment == WEBGL_GL_DEPTH_ATTACHMENT) {
        fb->depth_att = tex_id;
        fb->depth_is_rbo = 0;
    } else if (attachment == WEBGL_GL_STENCIL_ATTACHMENT) {
        fb->stencil_att = tex_id;
        fb->stencil_is_rbo = 0;
    } else if (attachment == WEBGL_GL_DEPTH_STENCIL_ATTACHMENT) {
        fb->depth_stencil_att = tex_id;
        fb->depth_stencil_is_rbo = 0;
    }
}

static void tf_sample_rgba_nearest(
    const uint8_t *src,
    uint32_t       sw,
    uint32_t       sh,
    double         sx,
    double         sy,
    uint8_t        out[4]
) {
    int64_t ix = (int64_t)sx;
    int64_t iy = (int64_t)sy;
    if (sx < 0.0) { ix -= 1; }
    if (sy < 0.0) { iy -= 1; }
    if (ix < 0 || iy < 0 || ix >= (int64_t)sw || iy >= (int64_t)sh) {
        out[0] = 0u;
        out[1] = 0u;
        out[2] = 0u;
        out[3] = 0u;
        return;
    }
    size_t p = ((size_t)iy * (size_t)sw + (size_t)ix) * 4u;
    out[0] = src[p + 0];
    out[1] = src[p + 1];
    out[2] = src[p + 2];
    out[3] = src[p + 3];
}

static void tf_sample_rgba_linear(
    const uint8_t *src,
    uint32_t       sw,
    uint32_t       sh,
    double         sx,
    double         sy,
    uint8_t        out[4]
) {
    double fx = sx - 0.5;
    double fy = sy - 0.5;
    int64_t x0 = (int64_t)fx;
    int64_t y0 = (int64_t)fy;
    if (fx < (double)x0) { x0 -= 1; }
    if (fy < (double)y0) { y0 -= 1; }
    double tx = fx - (double)x0;
    double ty = fy - (double)y0;
    int64_t x1 = x0 + 1;
    int64_t y1 = y0 + 1;
    if (x0 < 0) { x0 = 0; }
    if (y0 < 0) { y0 = 0; }
    if (x0 >= (int64_t)sw) { x0 = (int64_t)sw - 1; }
    if (y0 >= (int64_t)sh) { y0 = (int64_t)sh - 1; }
    if (x1 < 0) { x1 = 0; }
    if (y1 < 0) { y1 = 0; }
    if (x1 >= (int64_t)sw) { x1 = (int64_t)sw - 1; }
    if (y1 >= (int64_t)sh) { y1 = (int64_t)sh - 1; }

    const uint8_t *p00 = src + ((size_t)y0 * (size_t)sw + (size_t)x0) * 4u;
    const uint8_t *p10 = src + ((size_t)y0 * (size_t)sw + (size_t)x1) * 4u;
    const uint8_t *p01 = src + ((size_t)y1 * (size_t)sw + (size_t)x0) * 4u;
    const uint8_t *p11 = src + ((size_t)y1 * (size_t)sw + (size_t)x1) * 4u;
    double w00 = (1.0 - tx) * (1.0 - ty);
    double w10 = tx * (1.0 - ty);
    double w01 = (1.0 - tx) * ty;
    double w11 = tx * ty;
    for (int ch = 0; ch < 4; ch++) {
        double v = w00 * (double)p00[ch] + w10 * (double)p10[ch] +
                   w01 * (double)p01[ch] + w11 * (double)p11[ch] + 0.5;
        out[ch] = (v <= 0.0) ? 0u : (v >= 255.0 ? 255u : (uint8_t)v);
    }
}

static void tf_sw_blit_one_target(
    BridgeCtx     *c,
    const uint8_t *src,
    uint32_t       sw,
    uint32_t       sh,
    uint8_t       *dst,
    uint32_t       dw,
    uint32_t       dh,
    int32_t        src_x0,
    int32_t        src_y0,
    int32_t        src_x1,
    int32_t        src_y1,
    int32_t        dst_x0,
    int32_t        dst_y0,
    int32_t        dst_x1,
    int32_t        dst_y1,
    uint32_t       filter
) {
    if (!src || !dst || sw == 0 || sh == 0 || dw == 0 || dh == 0) {
        return;
    }
    int64_t dx_min = dst_x0 < dst_x1 ? (int64_t)dst_x0 : (int64_t)dst_x1;
    int64_t dx_max = dst_x0 < dst_x1 ? (int64_t)dst_x1 : (int64_t)dst_x0;
    int64_t dy_min = dst_y0 < dst_y1 ? (int64_t)dst_y0 : (int64_t)dst_y1;
    int64_t dy_max = dst_y0 < dst_y1 ? (int64_t)dst_y1 : (int64_t)dst_y0;
    if (dx_min == dx_max || dy_min == dy_max) {
        return;
    }
    int64_t cx0 = dx_min < 0 ? 0 : dx_min;
    int64_t cy0 = dy_min < 0 ? 0 : dy_min;
    int64_t cx1 = dx_max > (int64_t)dw ? (int64_t)dw : dx_max;
    int64_t cy1 = dy_max > (int64_t)dh ? (int64_t)dh : dy_max;
    if (c->scissor_enabled) {
        int64_t sx0 = (int64_t)c->scissor_x;
        int64_t sy0 = (int64_t)c->scissor_y;
        int64_t sx1 = sx0 + (int64_t)c->scissor_w;
        int64_t sy1 = sy0 + (int64_t)c->scissor_h;
        if (sx0 > cx0) { cx0 = sx0; }
        if (sy0 > cy0) { cy0 = sy0; }
        if (sx1 < cx1) { cx1 = sx1; }
        if (sy1 < cy1) { cy1 = sy1; }
    }
    if (cx0 >= cx1 || cy0 >= cy1) {
        return;
    }
    uint8_t *tmp_src = NULL;
    const uint8_t *read_ptr = src;
    if (src == dst) {
        size_t bytes = 0;
        if (webgl_internal_calc_rgba_bytes(sw, sh, &bytes)) {
            tmp_src = (uint8_t *)malloc(bytes);
            if (tmp_src) {
                memcpy(tmp_src, src, bytes);
                read_ptr = tmp_src;
            }
        }
    }
    double dst_span_x = (double)((int64_t)dst_x1 - (int64_t)dst_x0);
    double dst_span_y = (double)((int64_t)dst_y1 - (int64_t)dst_y0);
    double src_span_x = (double)((int64_t)src_x1 - (int64_t)src_x0);
    double src_span_y = (double)((int64_t)src_y1 - (int64_t)src_y0);
    int use_linear = (filter == (uint32_t)WEBGL_GL_LINEAR);

    for (int64_t dy = cy0; dy < cy1; dy++) {
        double v = ((double)dy + 0.5 - (double)dst_y0) / dst_span_y;
        double sy = (double)src_y0 + v * src_span_y;
        size_t dst_row = (size_t)dy * (size_t)dw * 4u;
        for (int64_t dx = cx0; dx < cx1; dx++) {
            double u = ((double)dx + 0.5 - (double)dst_x0) / dst_span_x;
            double sx = (double)src_x0 + u * src_span_x;
            uint8_t px[4];
            if (use_linear) {
                tf_sample_rgba_linear(read_ptr, sw, sh, sx, sy, px);
            } else {
                tf_sample_rgba_nearest(read_ptr, sw, sh, sx, sy, px);
            }
            size_t dp = dst_row + (size_t)dx * 4u;
            dst[dp + 0] = px[0];
            dst[dp + 1] = px[1];
            dst[dp + 2] = px[2];
            dst[dp + 3] = px[3];
        }
    }
    free(tmp_src);
}

void webgl_bridge_blit_framebuffer(
    uint32_t handle,
    int32_t  src_x0,
    int32_t  src_y0,
    int32_t  src_x1,
    int32_t  src_y1,
    int32_t  dst_x0,
    int32_t  dst_y0,
    int32_t  dst_x1,
    int32_t  dst_y1,
    uint32_t mask,
    uint32_t filter
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glBlitFramebuffer) {
            if (c->bound_read_fbo == 0) {
                webgl_internal_resolve_default_fbo(c);
            }
            c->gl.glBlitFramebuffer(
                src_x0, src_y0, src_x1, src_y1, dst_x0, dst_y0, dst_x1, dst_y1, mask, filter
            );
        }
        return;
    }
    if ((mask & WEBGL_GL_COLOR_BUFFER_BIT) == 0) {
        return;
    }
    const uint8_t *src_rgba = NULL;
    uint32_t sw = 0;
    uint32_t sh = 0;
    if (!tf_resolve_read_rgba(c, &src_rgba, &sw, &sh) || !src_rgba) {
        return;
    }
    if (c->bound_draw_fbo == 0) {
        tf_sw_blit_one_target(
            c, src_rgba, sw, sh, c->sw_rgba, c->width, c->height,
            src_x0, src_y0, src_x1, src_y1, dst_x0, dst_y0, dst_x1, dst_y1, filter
        );
        return;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_draw_fbo);
    if (!fb) {
        return;
    }
    for (uint32_t i = 0; i < 16u; i++) {
        uint32_t db = fb->draw_buffers[i];
        if (db >= WEBGL_GL_COLOR_ATTACHMENT0 && db <= WEBGL_GL_COLOR_ATTACHMENT15) {
            uint32_t ci = db - WEBGL_GL_COLOR_ATTACHMENT0;
            if (fb->color_attachments[ci] != 0 && !fb->color_is_rbo[ci]) {
                SwTexture *t = webgl_internal_sw_find_texture(c, fb->color_attachments[ci]);
                if (t && t->rgba) {
                    tf_sw_blit_one_target(
                        c, src_rgba, sw, sh, t->rgba, t->width, t->height,
                        src_x0, src_y0, src_x1, src_y1, dst_x0, dst_y0, dst_x1, dst_y1, filter
                    );
                }
            }
        }
    }
}

void webgl_bridge_read_buffer(uint32_t handle, uint32_t src) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glReadBuffer) {
            WebGlEnum real_src = src;
            if (c->bound_read_fbo == 0 && src == TF_GL_BACK) {
                real_src = WEBGL_GL_COLOR_ATTACHMENT0;
            }
            c->gl.glReadBuffer(real_src);
        }
        return;
    }
    if (c->bound_read_fbo != 0) {
        SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_read_fbo);
        if (fb) {
            fb->read_buffer = src;
        }
    }
}

void webgl_bridge_draw_buffers(uint32_t handle, WebGlUintsRo buffers) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_uints_ro_valid(buffers) || buffers.len > 16) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glDrawBuffers) {
            return;
        }
        WebGlEnum translated[16];
        for (int64_t i = 0; i < buffers.len; i++) {
            WebGlEnum b = buffers.data[i];
            if (c->bound_draw_fbo == 0 && b == TF_GL_BACK) {
                b = WEBGL_GL_COLOR_ATTACHMENT0;
            }
            translated[i] = b;
        }
        c->gl.glDrawBuffers((WebGlSizei)buffers.len, buffers.len > 0 ? translated : NULL);
        return;
    }
    if (c->bound_draw_fbo != 0) {
        SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_draw_fbo);
        if (fb) {
            for (int64_t i = 0; i < 16; i++) {
                fb->draw_buffers[i] = (i < buffers.len) ? buffers.data[i] : WEBGL_GL_NONE;
            }
        }
    }
}

void webgl_bridge_clear_bufferfv(
    uint32_t      handle,
    uint32_t      buffer,
    int32_t       drawbuffer,
    WebGlFloatsRo values
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_floats_ro_valid(values) || values.len <= 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glClearBufferfv) {
            c->gl.glClearBufferfv(buffer, drawbuffer, values.data);
        }
        return;
    }
    if (buffer == TF_GL_COLOR && values.len >= 4) {
        tf_sw_clear_drawbuffer_rgba(
            c, drawbuffer,
            webgl_internal_float_to_u8(values.data[0]),
            webgl_internal_float_to_u8(values.data[1]),
            webgl_internal_float_to_u8(values.data[2]),
            webgl_internal_float_to_u8(values.data[3])
        );
    }
}

void webgl_bridge_clear_bufferiv(
    uint32_t    handle,
    uint32_t    buffer,
    int32_t     drawbuffer,
    WebGlIntsRo values
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_ints_ro_valid(values) || values.len <= 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glClearBufferiv) {
            c->gl.glClearBufferiv(buffer, drawbuffer, values.data);
        }
        return;
    }
    if (buffer == TF_GL_COLOR && values.len >= 4) {
        tf_sw_clear_drawbuffer_rgba(
            c, drawbuffer,
            tf_clamp_i32_u8(values.data[0]),
            tf_clamp_i32_u8(values.data[1]),
            tf_clamp_i32_u8(values.data[2]),
            tf_clamp_i32_u8(values.data[3])
        );
    }
}

void webgl_bridge_clear_bufferuiv(
    uint32_t     handle,
    uint32_t     buffer,
    int32_t      drawbuffer,
    WebGlUintsRo values
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_uints_ro_valid(values) || values.len <= 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glClearBufferuiv) {
            c->gl.glClearBufferuiv(buffer, drawbuffer, values.data);
        }
        return;
    }
    if (buffer == TF_GL_COLOR && values.len >= 4) {
        tf_sw_clear_drawbuffer_rgba(
            c, drawbuffer,
            tf_clamp_u32_u8(values.data[0]),
            tf_clamp_u32_u8(values.data[1]),
            tf_clamp_u32_u8(values.data[2]),
            tf_clamp_u32_u8(values.data[3])
        );
    }
}

void webgl_bridge_clear_bufferfi(
    uint32_t handle,
    uint32_t buffer,
    int32_t  drawbuffer,
    float    depth,
    int32_t  stencil
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glClearBufferfi) {
        return;
    }
    c->gl.glClearBufferfi(buffer, drawbuffer, depth, stencil);
}

void webgl_bridge_invalidate_framebuffer(
    uint32_t     handle,
    uint32_t     target,
    WebGlUintsRo attachments
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_uints_ro_valid(attachments) ||
        !webgl_internal_is_angle_ctx(c) || !c->gl.glInvalidateFramebuffer) {
        return;
    }
    if (attachments.len == 0) {
        return;
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    if (fbo_id != 0) {
        c->gl.glInvalidateFramebuffer(target, (WebGlSizei)attachments.len, attachments.data);
        return;
    }
    WebGlEnum tmp[32];
    int64_t n = attachments.len > 32 ? 32 : attachments.len;
    for (int64_t i = 0; i < n; i++) {
        tmp[i] = tf_translate_default_fbo_inval_att(attachments.data[i]);
    }
    c->gl.glInvalidateFramebuffer(target, (WebGlSizei)n, tmp);
}

void webgl_bridge_invalidate_sub_framebuffer(
    uint32_t     handle,
    uint32_t     target,
    WebGlUintsRo attachments,
    int32_t      x,
    int32_t      y,
    int32_t      width,
    int32_t      height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_uints_ro_valid(attachments) ||
        !webgl_internal_is_angle_ctx(c) || !c->gl.glInvalidateSubFramebuffer) {
        return;
    }
    if (attachments.len == 0) {
        return;
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    if (fbo_id != 0) {
        c->gl.glInvalidateSubFramebuffer(
            target, (WebGlSizei)attachments.len, attachments.data, x, y, width, height
        );
        return;
    }
    WebGlEnum tmp[32];
    int64_t n = attachments.len > 32 ? 32 : attachments.len;
    for (int64_t i = 0; i < n; i++) {
        tmp[i] = tf_translate_default_fbo_inval_att(attachments.data[i]);
    }
    c->gl.glInvalidateSubFramebuffer(target, (WebGlSizei)n, tmp, x, y, width, height);
}

static void tf_sw_write_read_pixel(
    uint8_t       *dst_row,
    int32_t        col,
    const uint8_t *src_px,
    uint32_t       format,
    uint32_t       pixel_type,
    size_t         bpp,
    int            force_opaque
) {
    uint8_t r = src_px ? src_px[0] : 0u;
    uint8_t g = src_px ? src_px[1] : 0u;
    uint8_t b = src_px ? src_px[2] : 0u;
    uint8_t a = force_opaque ? 255u : (src_px ? src_px[3] : 0u);
    if (format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
        dst_row[(size_t)col * 4u + 0u] = r;
        dst_row[(size_t)col * 4u + 1u] = g;
        dst_row[(size_t)col * 4u + 2u] = b;
        dst_row[(size_t)col * 4u + 3u] = a;
    } else if (format == WEBGL_GL_RGB && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
        dst_row[(size_t)col * 3u + 0u] = r;
        dst_row[(size_t)col * 3u + 1u] = g;
        dst_row[(size_t)col * 3u + 2u] = b;
    } else if (format == WEBGL_GL_RG && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
        dst_row[(size_t)col * 2u + 0u] = r;
        dst_row[(size_t)col * 2u + 1u] = g;
    } else if (format == WEBGL_GL_RED && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
        dst_row[(size_t)col] = r;
    } else if (format == WEBGL_GL_ALPHA && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
        dst_row[(size_t)col] = a;
    } else {
        memset(dst_row + (size_t)col * bpp, 0, bpp);
    }
}

static void tf_sw_pack_read_pixels(
    BridgeCtx *c,
    int32_t    x,
    int32_t    y,
    int32_t    width,
    int32_t    height,
    uint32_t   format,
    uint32_t   pixel_type,
    uint8_t   *dst,
    size_t     dst_len
) {
    if (!dst || width <= 0 || height <= 0) {
        return;
    }
    size_t bpp = webgl_internal_tex_bpp(format, pixel_type);
    if (bpp == 0) {
        return;
    }
    uint64_t align = (c->pack_alignment > 0) ? (uint64_t)(uint32_t)c->pack_alignment : 4u;
    uint64_t row_pixels = (c->pack_row_length > 0)
        ? (uint64_t)(uint32_t)c->pack_row_length : (uint64_t)(uint32_t)width;
    uint64_t row_raw = (uint64_t)(uint32_t)width * (uint64_t)bpp;
    if (row_pixels > (uint64_t)dst_len / (uint64_t)bpp) {
        return;
    }
    uint64_t row_unaligned = row_pixels * (uint64_t)bpp;
    if (row_unaligned > UINT64_MAX - align) {
        return;
    }
    uint64_t row_stride = ((row_unaligned + align - 1u) / align) * align;
    if (row_stride == 0) {
        return;
    }
    uint64_t skip_rows = (c->pack_skip_rows > 0) ? (uint64_t)(uint32_t)c->pack_skip_rows : 0u;
    uint64_t skip_px = (c->pack_skip_pixels > 0) ? (uint64_t)(uint32_t)c->pack_skip_pixels : 0u;
    if (skip_rows > (uint64_t)dst_len / row_stride || skip_px > (uint64_t)dst_len / (uint64_t)bpp) {
        return;
    }
    uint64_t skip_rows_bytes = skip_rows * row_stride;
    uint64_t skip_px_bytes = skip_px * (uint64_t)bpp;
    if (skip_rows_bytes > (uint64_t)dst_len || skip_px_bytes > (uint64_t)dst_len - skip_rows_bytes) {
        return;
    }
    uint64_t start_off = skip_rows_bytes + skip_px_bytes;
    uint64_t rem = (uint64_t)dst_len - start_off;
    if (height > 1 && (uint64_t)(uint32_t)(height - 1) > rem / row_stride) {
        return;
    }
    uint64_t last_y_off = (uint64_t)(uint32_t)(height - 1) * row_stride;
    if (last_y_off > rem || row_raw > rem - last_y_off) {
        return;
    }

    const uint8_t *src_rgba = NULL;
    uint32_t src_w = 0;
    uint32_t src_h = 0;
    if (!tf_resolve_read_rgba(c, &src_rgba, &src_w, &src_h)) {
        return;
    }

    int force_opaque = (c->bound_read_fbo == 0 && (c->attr_flags & WEBGL_ATTR_ALPHA) == 0);
    for (int32_t row = 0; row < height; row++) {
        int64_t sy = (int64_t)y + (int64_t)row;
        if (sy < 0 || sy >= (int64_t)src_h) {
            continue;
        }
        uint8_t *dst_row = dst + (size_t)(start_off + (uint64_t)(uint32_t)row * row_stride);
        for (int32_t col = 0; col < width; col++) {
            int64_t sx = (int64_t)x + (int64_t)col;
            if (sx < 0 || sx >= (int64_t)src_w) {
                continue;
            }
            const uint8_t *src_px = src_rgba
                ? (src_rgba + ((size_t)sy * (size_t)src_w + (size_t)sx) * 4u)
                : NULL;
            tf_sw_write_read_pixel(dst_row, col, src_px, format, pixel_type, bpp, force_opaque);
        }
    }
}

void webgl_bridge_read_pixels(
    uint32_t     handle,
    int32_t      x,
    int32_t      y,
    int32_t      width,
    int32_t      height,
    uint32_t     format,
    uint32_t     pixel_type,
    WebGlBytesRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_rw_valid(dst) || width <= 0 || height <= 0) {
        return;
    }
    int force_opaque = (c->bound_read_fbo == 0 && (c->attr_flags & WEBGL_ATTR_ALPHA) == 0);
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->bound_read_fbo == 0) {
            webgl_internal_resolve_default_fbo(c);
        }
        c->gl.glFinish();
        c->gl.glReadPixels(x, y, width, height, format, pixel_type, dst.data);
        if (force_opaque && format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE) {
            tf_force_opaque_pack_rgba(c, x, y, width, height, dst.data, (size_t)dst.len);
        }
        return;
    }
    tf_sw_pack_read_pixels(c, x, y, width, height, format, pixel_type, dst.data, (size_t)dst.len);
}

void webgl_bridge_read_pixels_pbo(
    uint32_t handle,
    int32_t  x,
    int32_t  y,
    int32_t  width,
    int32_t  height,
    uint32_t format,
    uint32_t pixel_type,
    uint64_t pbo_offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || width <= 0 || height <= 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->bound_read_fbo == 0) {
            webgl_internal_resolve_default_fbo(c);
        }
        c->gl.glFinish();
        c->gl.glReadPixels(x, y, width, height, format, pixel_type, (void *)(uintptr_t)pbo_offset);
        return;
    }
    SwBuffer *pbo = webgl_internal_sw_bound_buffer(c, WEBGL_GL_PIXEL_PACK_BUFFER);
    if (!pbo || !pbo->data || pbo_offset > pbo->byte_len) {
        return;
    }
    tf_sw_pack_read_pixels(
        c, x, y, width, height, format, pixel_type,
        pbo->data + (size_t)pbo_offset, pbo->byte_len - (size_t)pbo_offset
    );
}
