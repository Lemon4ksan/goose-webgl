// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/bridge_pipeline_queries.c - C11 bridge for pipeline state, masks, blend,
// stencil, raster state, pixel store, shader/program ops & reflection, all
// WebGL 1.0/2.0 uniforms, generic vertex attribs, extensions, and get* queries.

#include "angle_bridge_internal.h"

// ---- Additional GL constants used locally in this translation unit ---------

#define PQ_GL_FLOAT_VEC2                   0x8B50u
#define PQ_GL_FLOAT_VEC3                   0x8B51u
#define PQ_GL_FLOAT_VEC4                   0x8B52u
#define PQ_GL_INT_VEC2                     0x8B53u
#define PQ_GL_INT_VEC3                     0x8B54u
#define PQ_GL_INT_VEC4                     0x8B55u
#define PQ_GL_BOOL                         0x8B56u
#define PQ_GL_BOOL_VEC2                    0x8B57u
#define PQ_GL_BOOL_VEC3                    0x8B58u
#define PQ_GL_BOOL_VEC4                    0x8B59u
#define PQ_GL_FLOAT_MAT2                   0x8B5Au
#define PQ_GL_FLOAT_MAT3                   0x8B5Bu
#define PQ_GL_FLOAT_MAT4                   0x8B5Cu
#define PQ_GL_SAMPLER_2D                   0x8B5Eu
#define PQ_GL_SAMPLER_3D                   0x8B5Fu
#define PQ_GL_SAMPLER_CUBE                 0x8B60u
#define PQ_GL_SAMPLER_2D_SHADOW            0x8B62u
#define PQ_GL_FLOAT_MAT2X3                 0x8B65u
#define PQ_GL_FLOAT_MAT2X4                 0x8B66u
#define PQ_GL_FLOAT_MAT3X2                 0x8B67u
#define PQ_GL_FLOAT_MAT3X4                 0x8B68u
#define PQ_GL_FLOAT_MAT4X2                 0x8B69u
#define PQ_GL_FLOAT_MAT4X3                 0x8B6Au
#define PQ_GL_SAMPLER_2D_ARRAY             0x8DC1u
#define PQ_GL_UNSIGNED_INT_VEC2            0x8DC6u
#define PQ_GL_UNSIGNED_INT_VEC3            0x8DC7u
#define PQ_GL_UNSIGNED_INT_VEC4            0x8DC8u
#define PQ_GL_INT_SAMPLER_2D               0x8DCAu
#define PQ_GL_UNSIGNED_INT_SAMPLER_2D      0x8DD2u

#define PQ_GL_FRONT                        0x0404u
#define PQ_GL_BACK                         0x0405u
#define PQ_GL_FRONT_AND_BACK               0x0408u
#define PQ_GL_DEPTH                        0x1801u
#define PQ_GL_STENCIL                      0x1802u
#define PQ_GL_LOW_FLOAT                    0x8DF0u
#define PQ_GL_MEDIUM_FLOAT                 0x8DF1u
#define PQ_GL_HIGH_FLOAT                   0x8DF2u
#define PQ_GL_LOW_INT                      0x8DF3u
#define PQ_GL_MEDIUM_INT                   0x8DF4u
#define PQ_GL_HIGH_INT                     0x8DF5u
#define PQ_GL_SHADING_LANGUAGE_VERSION     0x8B8Cu
#define PQ_GL_UNMASKED_VENDOR_WEBGL        0x9245u
#define PQ_GL_UNMASKED_RENDERER_WEBGL      0x9246u
#define PQ_GL_ACTIVE_UNIFORMS              0x8B86u
#define PQ_GL_ACTIVE_ATTRIBUTES            0x8B89u
#define PQ_GL_ACTIVE_UNIFORM_BLOCKS        0x8A36u
#define PQ_GL_ALIASED_POINT_SIZE_RANGE     0x846Du
#define PQ_GL_ALIASED_LINE_WIDTH_RANGE     0x846Eu
#define PQ_GL_MAX_TEXTURE_LOD_BIAS         0x84FDu

// ---- Context / Misc / Pixel Store ------------------------------------------

void webgl_bridge_flush(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glFlush();
}

void webgl_bridge_finish(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glFinish();
}

void webgl_bridge_hint(uint32_t handle, uint32_t target, uint32_t mode) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glHint(target, mode);
}

void webgl_bridge_pixel_storei(uint32_t handle, uint32_t pname, int32_t param) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (pname == WEBGL_GL_UNPACK_FLIP_Y_WEBGL) {
        c->unpack_flip_y = param ? 1 : 0;
        return;
    }
    if (pname == WEBGL_GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL) {
        c->unpack_premultiply_alpha = param ? 1 : 0;
        return;
    }
    if (pname == WEBGL_GL_PACK_ALIGNMENT) { c->pack_alignment = param; }
    else if (pname == WEBGL_GL_PACK_ROW_LENGTH) { c->pack_row_length = param; }
    else if (pname == WEBGL_GL_PACK_SKIP_PIXELS) { c->pack_skip_pixels = param; }
    else if (pname == WEBGL_GL_PACK_SKIP_ROWS) { c->pack_skip_rows = param; }
    else if (pname == WEBGL_GL_UNPACK_ALIGNMENT) { c->unpack_alignment = param; }
    else if (pname == WEBGL_GL_UNPACK_ROW_LENGTH) { c->unpack_row_length = param; }
    else if (pname == WEBGL_GL_UNPACK_SKIP_PIXELS) { c->unpack_skip_pixels = param; }
    else if (pname == WEBGL_GL_UNPACK_SKIP_ROWS) { c->unpack_skip_rows = param; }
    else if (pname == WEBGL_GL_UNPACK_IMAGE_HEIGHT) { c->unpack_image_height = param; }
    else if (pname == WEBGL_GL_UNPACK_SKIP_IMAGES) { c->unpack_skip_images = param; }

    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glPixelStorei(pname, param);
    }
}

extern int32_t is_extension_supported_native(uint32_t handle, WebGlBytesRo name);

static size_t pq_append_ext_token(WebGlBytesRw dst, size_t pos, const char *tok) {
    if (!tok || tok[0] == '\0') {
        return pos;
    }
    size_t tlen = strlen(tok);
    size_t cap = (size_t)dst.len;
    size_t need = (pos > 0 ? 1u : 0u) + tlen;
    if (pos + need > cap) {
        return pos;
    }
    if (pos > 0) {
        dst.data[pos++] = ' ';
    }
    memcpy(dst.data + pos, tok, tlen);
    return pos + tlen;
}

int32_t webgl_bridge_get_supported_extensions(uint32_t handle, WebGlBytesRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_rw_valid(dst) || dst.len == 0) {
        return 0;
    }
    static const char *const kWebGlExtNames[] = {
        "EXT_texture_filter_anisotropic",
        "WEBGL_debug_renderer_info",
        "WEBGL_lose_context",
        "KHR_parallel_shader_compile",
        "WEBGL_multi_draw",
        "EXT_disjoint_timer_query_webgl2",
        "EXT_color_buffer_float",
        "EXT_color_buffer_half_float",
        "OES_texture_float_linear",
        "EXT_float_blend",
        "OES_element_index_uint",
        "OES_standard_derivatives",
        "OES_vertex_array_object",
        "ANGLE_instanced_arrays",
        "OES_texture_half_float",
        "OES_texture_float",
        "WEBGL_color_buffer_float",
    };
    size_t pos = 0;
    size_t n_webgl = sizeof(kWebGlExtNames) / sizeof(kWebGlExtNames[0]);
    for (size_t i = 0; i < n_webgl; i++) {
        WebGlBytesRo probe = {
            (const uint8_t *)kWebGlExtNames[i],
            (int64_t)strlen(kWebGlExtNames[i])
        };
        if (is_extension_supported_native(handle, probe) != 0) {
            pos = pq_append_ext_token(dst, pos, kWebGlExtNames[i]);
        }
    }
    return (int32_t)pos;
}

// ---- Masks / Blend / Stencil / Raster State --------------------------------

void webgl_bridge_color_mask(uint32_t handle, int32_t r, int32_t g, int32_t b, int32_t a) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->color_mask[0] = r ? 1 : 0;
    c->color_mask[1] = g ? 1 : 0;
    c->color_mask[2] = b ? 1 : 0;
    c->color_mask[3] = a ? 1 : 0;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glColorMask(r ? 1u : 0u, g ? 1u : 0u, b ? 1u : 0u, a ? 1u : 0u);
    }
}

void webgl_bridge_depth_mask(uint32_t handle, int32_t flag) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->depth_mask = flag ? 1 : 0;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glDepthMask(flag ? 1u : 0u);
    }
}

void webgl_bridge_stencil_mask(uint32_t handle, uint32_t mask) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->stencil_mask_front = mask;
    c->stencil_mask_back = mask;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glStencilMask(mask);
    }
}

void webgl_bridge_stencil_mask_separate(uint32_t handle, uint32_t face, uint32_t mask) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (face == PQ_GL_FRONT || face == PQ_GL_FRONT_AND_BACK) {
        c->stencil_mask_front = mask;
    }
    if (face == PQ_GL_BACK || face == PQ_GL_FRONT_AND_BACK) {
        c->stencil_mask_back = mask;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glStencilMaskSeparate(face, mask);
    }
}

void webgl_bridge_blend_color(uint32_t handle, float r, float g, float b, float a) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendColor(r, g, b, a);
}

void webgl_bridge_blend_equation(uint32_t handle, uint32_t mode) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendEquation(mode);
}

void webgl_bridge_blend_equation_separate(uint32_t handle, uint32_t mode_rgb, uint32_t mode_alpha) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendEquationSeparate(mode_rgb, mode_alpha);
}

void webgl_bridge_blend_func_separate(
    uint32_t handle,
    uint32_t src_rgb,
    uint32_t dst_rgb,
    uint32_t src_alpha,
    uint32_t dst_alpha
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendFuncSeparate(src_rgb, dst_rgb, src_alpha, dst_alpha);
}

void webgl_bridge_stencil_func(uint32_t handle, uint32_t func, int32_t ref_val, uint32_t mask) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glStencilFunc(func, ref_val, mask);
}

void webgl_bridge_stencil_func_separate(
    uint32_t handle,
    uint32_t face,
    uint32_t func,
    int32_t  ref_val,
    uint32_t mask
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glStencilFuncSeparate(face, func, ref_val, mask);
}

void webgl_bridge_stencil_op(uint32_t handle, uint32_t fail, uint32_t zfail, uint32_t zpass) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glStencilOp(fail, zfail, zpass);
}

void webgl_bridge_stencil_op_separate(
    uint32_t handle,
    uint32_t face,
    uint32_t fail,
    uint32_t zfail,
    uint32_t zpass
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glStencilOpSeparate(face, fail, zfail, zpass);
}

void webgl_bridge_depth_range(uint32_t handle, float z_near, float z_far) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glDepthRangef(z_near, z_far);
}

void webgl_bridge_line_width(uint32_t handle, float width) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glLineWidth(width);
}

void webgl_bridge_polygon_offset(uint32_t handle, float factor, float units) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glPolygonOffset(factor, units);
}

void webgl_bridge_sample_coverage(uint32_t handle, float value, int32_t invert) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glSampleCoverage(value, invert ? 1u : 0u);
}

// ---- Shader & Program Operations -------------------------------------------

void webgl_bridge_bind_attrib_location(uint32_t handle, uint32_t prog_id, uint32_t index, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 ||
        !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glBindAttribLocation(prog_id, index, name_buf);
    }
}

void webgl_bridge_detach_shader(uint32_t handle, uint32_t prog_id, uint32_t shader_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || shader_id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glDetachShader(prog_id, shader_id);
        return;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return;
    }
    if (pr->vs_id == shader_id) {
        pr->vs_id = 0;
    } else if (pr->fs_id == shader_id) {
        pr->fs_id = 0;
    }
}

int32_t webgl_bridge_validate_program(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glValidateProgram(prog_id);
        WebGlInt ok = 0;
        c->gl.glGetProgramiv(prog_id, WEBGL_GL_VALIDATE_STATUS, &ok);
        return ok != 0 ? 1 : 0;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    pr->validate_ok = pr->link_ok ? 1 : 0;
    return pr->validate_ok;
}

// ---- Remaining Uniforms (WebGL 1.0 + 2.0) ----------------------------------

void webgl_bridge_uniform2i(uint32_t handle, int32_t loc, int32_t v0, int32_t v1) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    c->gl.glUniform2i(loc, v0, v1);
}

void webgl_bridge_uniform3i(uint32_t handle, int32_t loc, int32_t v0, int32_t v1, int32_t v2) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    c->gl.glUniform3i(loc, v0, v1, v2);
}

void webgl_bridge_uniform4i(uint32_t handle, int32_t loc, int32_t v0, int32_t v1, int32_t v2, int32_t v3) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    c->gl.glUniform4i(loc, v0, v1, v2, v3);
}

void webgl_bridge_uniform_iv(uint32_t handle, int32_t loc, int32_t comps, WebGlIntsRo value) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_ints_ro_valid(value) || comps < 1 || comps > 4) { return; }
    if (value.len < comps || (value.len % comps) != 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    WebGlSizei count = (WebGlSizei)(value.len / comps);
    if (comps == 1) { c->gl.glUniform1iv(loc, count, value.data); }
    else if (comps == 2) { c->gl.glUniform2iv(loc, count, value.data); }
    else if (comps == 3) { c->gl.glUniform3iv(loc, count, value.data); }
    else { c->gl.glUniform4iv(loc, count, value.data); }
}

void webgl_bridge_uniform_fv(uint32_t handle, int32_t loc, int32_t comps, WebGlFloatsRo value) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_floats_ro_valid(value) || comps < 1 || comps > 4) { return; }
    if (value.len < comps || (value.len % comps) != 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    WebGlSizei count = (WebGlSizei)(value.len / comps);
    if (comps == 1) { c->gl.glUniform1fv(loc, count, value.data); }
    else if (comps == 2) { c->gl.glUniform2fv(loc, count, value.data); }
    else if (comps == 3) { c->gl.glUniform3fv(loc, count, value.data); }
    else { c->gl.glUniform4fv(loc, count, value.data); }
}

void webgl_bridge_uniform1ui(uint32_t handle, int32_t loc, uint32_t v0) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c) || !c->gl.glUniform1ui) { return; }
    c->gl.glUniform1ui(loc, v0);
}

void webgl_bridge_uniform2ui(uint32_t handle, int32_t loc, uint32_t v0, uint32_t v1) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c) || !c->gl.glUniform2ui) { return; }
    c->gl.glUniform2ui(loc, v0, v1);
}

void webgl_bridge_uniform3ui(uint32_t handle, int32_t loc, uint32_t v0, uint32_t v1, uint32_t v2) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c) || !c->gl.glUniform3ui) { return; }
    c->gl.glUniform3ui(loc, v0, v1, v2);
}

void webgl_bridge_uniform4ui(uint32_t handle, int32_t loc, uint32_t v0, uint32_t v1, uint32_t v2, uint32_t v3) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c) || !c->gl.glUniform4ui) { return; }
    c->gl.glUniform4ui(loc, v0, v1, v2, v3);
}

void webgl_bridge_uniform_uiv(uint32_t handle, int32_t loc, int32_t comps, WebGlUintsRo value) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_uints_ro_valid(value) || comps < 1 || comps > 4) { return; }
    if (value.len < comps || (value.len % comps) != 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    WebGlSizei count = (WebGlSizei)(value.len / comps);
    if (comps == 1 && c->gl.glUniform1uiv) { c->gl.glUniform1uiv(loc, count, value.data); }
    else if (comps == 2 && c->gl.glUniform2uiv) { c->gl.glUniform2uiv(loc, count, value.data); }
    else if (comps == 3 && c->gl.glUniform3uiv) { c->gl.glUniform3uiv(loc, count, value.data); }
    else if (comps == 4 && c->gl.glUniform4uiv) { c->gl.glUniform4uiv(loc, count, value.data); }
}

void webgl_bridge_uniform_matrix_fv(
    uint32_t      handle,
    int32_t       loc,
    int32_t       cols,
    int32_t       rows,
    int32_t       transpose,
    WebGlFloatsRo value
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    int32_t stride = cols * rows;
    if (!c || loc < 0 || stride <= 0 || !webgl_internal_floats_ro_valid(value)) { return; }
    if (value.len < stride || (value.len % stride) != 0 || !webgl_internal_is_angle_ctx(c)) { return; }
    WebGlSizei count = (WebGlSizei)(value.len / stride);
    WebGlBoolean tr = transpose ? 1u : 0u;
    if (cols == 2 && rows == 2) { c->gl.glUniformMatrix2fv(loc, count, tr, value.data); }
    else if (cols == 3 && rows == 3) { c->gl.glUniformMatrix3fv(loc, count, tr, value.data); }
    else if (cols == 2 && rows == 3 && c->gl.glUniformMatrix2x3fv) { c->gl.glUniformMatrix2x3fv(loc, count, tr, value.data); }
    else if (cols == 3 && rows == 2 && c->gl.glUniformMatrix3x2fv) { c->gl.glUniformMatrix3x2fv(loc, count, tr, value.data); }
    else if (cols == 2 && rows == 4 && c->gl.glUniformMatrix2x4fv) { c->gl.glUniformMatrix2x4fv(loc, count, tr, value.data); }
    else if (cols == 4 && rows == 2 && c->gl.glUniformMatrix4x2fv) { c->gl.glUniformMatrix4x2fv(loc, count, tr, value.data); }
    else if (cols == 3 && rows == 4 && c->gl.glUniformMatrix3x4fv) { c->gl.glUniformMatrix3x4fv(loc, count, tr, value.data); }
    else if (cols == 4 && rows == 3 && c->gl.glUniformMatrix4x3fv) { c->gl.glUniformMatrix4x3fv(loc, count, tr, value.data); }
}

// ---- Generic Vertex Attributes ---------------------------------------------

void webgl_bridge_vertex_attrib4f(uint32_t handle, uint32_t index, float x, float y, float z, float w) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) { return; }
    c->gl.glVertexAttrib4f(index, x, y, z, w);
}

void webgl_bridge_vertex_attrib_i4i(uint32_t handle, uint32_t index, int32_t x, int32_t y, int32_t z, int32_t w) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glVertexAttribI4i) { return; }
    c->gl.glVertexAttribI4i(index, x, y, z, w);
}

void webgl_bridge_vertex_attrib_i4ui(uint32_t handle, uint32_t index, uint32_t x, uint32_t y, uint32_t z, uint32_t w) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glVertexAttribI4ui) { return; }
    c->gl.glVertexAttribI4ui(index, x, y, z, w);
}

// ---- GLSL Source Scanner for Deterministic SoftwareNull Reflection ---------

static int pq_is_ws(char ch) {
    return ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n';
}

static int pq_is_ident(char ch) {
    return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
           (ch >= '0' && ch <= '9') || ch == '_';
}

static uint32_t pq_glsl_type_enum(const char *tok, size_t len) {
    if (len == 5 && memcmp(tok, "float", 5) == 0) { return WEBGL_GL_FLOAT; }
    if (len == 4 && memcmp(tok, "vec2", 4) == 0) { return PQ_GL_FLOAT_VEC2; }
    if (len == 4 && memcmp(tok, "vec3", 4) == 0) { return PQ_GL_FLOAT_VEC3; }
    if (len == 4 && memcmp(tok, "vec4", 4) == 0) { return PQ_GL_FLOAT_VEC4; }
    if (len == 3 && memcmp(tok, "int", 3) == 0) { return WEBGL_GL_INT; }
    if (len == 5 && memcmp(tok, "ivec2", 5) == 0) { return PQ_GL_INT_VEC2; }
    if (len == 5 && memcmp(tok, "ivec3", 5) == 0) { return PQ_GL_INT_VEC3; }
    if (len == 5 && memcmp(tok, "ivec4", 5) == 0) { return PQ_GL_INT_VEC4; }
    if (len == 4 && memcmp(tok, "uint", 4) == 0) { return WEBGL_GL_UNSIGNED_INT; }
    if (len == 5 && memcmp(tok, "uvec2", 5) == 0) { return PQ_GL_UNSIGNED_INT_VEC2; }
    if (len == 5 && memcmp(tok, "uvec3", 5) == 0) { return PQ_GL_UNSIGNED_INT_VEC3; }
    if (len == 5 && memcmp(tok, "uvec4", 5) == 0) { return PQ_GL_UNSIGNED_INT_VEC4; }
    if (len == 4 && memcmp(tok, "bool", 4) == 0) { return PQ_GL_BOOL; }
    if (len == 5 && memcmp(tok, "bvec2", 5) == 0) { return PQ_GL_BOOL_VEC2; }
    if (len == 5 && memcmp(tok, "bvec3", 5) == 0) { return PQ_GL_BOOL_VEC3; }
    if (len == 5 && memcmp(tok, "bvec4", 5) == 0) { return PQ_GL_BOOL_VEC4; }
    if (len == 4 && memcmp(tok, "mat2", 4) == 0) { return PQ_GL_FLOAT_MAT2; }
    if (len == 4 && memcmp(tok, "mat3", 4) == 0) { return PQ_GL_FLOAT_MAT3; }
    if (len == 4 && memcmp(tok, "mat4", 4) == 0) { return PQ_GL_FLOAT_MAT4; }
    if (len == 6 && memcmp(tok, "mat2x3", 6) == 0) { return PQ_GL_FLOAT_MAT2X3; }
    if (len == 6 && memcmp(tok, "mat2x4", 6) == 0) { return PQ_GL_FLOAT_MAT2X4; }
    if (len == 6 && memcmp(tok, "mat3x2", 6) == 0) { return PQ_GL_FLOAT_MAT3X2; }
    if (len == 6 && memcmp(tok, "mat3x4", 6) == 0) { return PQ_GL_FLOAT_MAT3X4; }
    if (len == 6 && memcmp(tok, "mat4x2", 6) == 0) { return PQ_GL_FLOAT_MAT4X2; }
    if (len == 6 && memcmp(tok, "mat4x3", 6) == 0) { return PQ_GL_FLOAT_MAT4X3; }
    if (len == 9 && memcmp(tok, "sampler2D", 9) == 0) { return PQ_GL_SAMPLER_2D; }
    if (len == 9 && memcmp(tok, "sampler3D", 9) == 0) { return PQ_GL_SAMPLER_3D; }
    if (len == 11 && memcmp(tok, "samplerCube", 11) == 0) { return PQ_GL_SAMPLER_CUBE; }
    if (len == 15 && memcmp(tok, "sampler2DShadow", 15) == 0) { return PQ_GL_SAMPLER_2D_SHADOW; }
    if (len == 14 && memcmp(tok, "sampler2DArray", 14) == 0) { return PQ_GL_SAMPLER_2D_ARRAY; }
    if (len == 10 && memcmp(tok, "isampler2D", 10) == 0) { return PQ_GL_INT_SAMPLER_2D; }
    if (len == 10 && memcmp(tok, "usampler2D", 10) == 0) { return PQ_GL_UNSIGNED_INT_SAMPLER_2D; }
    return 0;
}

static size_t pq_skip_ws(const char *s, size_t n, size_t p) {
    while (p < n && pq_is_ws(s[p])) {
        p++;
    }
    return p;
}

static size_t pq_read_ident(const char *s, size_t n, size_t p, size_t *out_start, size_t *out_len) {
    p = pq_skip_ws(s, n, p);
    *out_start = p;
    while (p < n && pq_is_ident(s[p])) {
        p++;
    }
    *out_len = p - *out_start;
    return p;
}

static int pq_is_precision_qual(const char *tok, size_t len) {
    return (len == 4 && memcmp(tok, "lowp", 4) == 0) ||
           (len == 7 && memcmp(tok, "mediump", 7) == 0) ||
           (len == 5 && memcmp(tok, "highp", 5) == 0);
}

typedef struct {
    uint32_t type;
    int32_t  size;
    char     name[128];
} PqActiveDecl;

// kind: 0 = attrib (`attribute`/`in`), 1 = uniform (`uniform <type> <name>`), 2 = uniform block (`uniform <name> {`)
static uint32_t pq_scan_decls(const char *src, size_t n, int kind, PqActiveDecl *out, uint32_t max_out) {
    if (!src || n == 0) {
        return 0;
    }
    uint32_t count = 0;
    int brace_depth = 0;
    size_t p = 0;
    while (p < n) {
        if (src[p] == '{') { brace_depth++; p++; continue; }
        if (src[p] == '}') { if (brace_depth > 0) { brace_depth--; } p++; continue; }
        if (brace_depth > 0 || !pq_is_ident(src[p])) { p++; continue; }

        size_t kw_s = 0, kw_l = 0;
        p = pq_read_ident(src, n, p, &kw_s, &kw_l);
        int match_kw = 0;
        if (kind == 0) {
            match_kw = (kw_l == 9 && memcmp(src + kw_s, "attribute", 9) == 0) ||
                       (kw_l == 2 && memcmp(src + kw_s, "in", 2) == 0);
        } else {
            match_kw = (kw_l == 7 && memcmp(src + kw_s, "uniform", 7) == 0);
        }
        if (!match_kw) {
            continue;
        }
        size_t t_s = 0, t_l = 0;
        size_t q = pq_read_ident(src, n, p, &t_s, &t_l);
        if (pq_is_precision_qual(src + t_s, t_l)) {
            q = pq_read_ident(src, n, q, &t_s, &t_l);
        }
        size_t q_after_type = pq_skip_ws(src, n, q);
        if (kind == 2) {
            if (t_l > 0 && q_after_type < n && src[q_after_type] == '{') {
                if (out && count < max_out) {
                    size_t cl = t_l < 127u ? t_l : 127u;
                    memcpy(out[count].name, src + t_s, cl);
                    out[count].name[cl] = '\0';
                    out[count].type = 0;
                    out[count].size = 1;
                }
                count++;
                p = q_after_type;
            }
            continue;
        }
        if (q_after_type < n && src[q_after_type] == '{') {
            p = q_after_type;
            continue;
        }
        uint32_t gl_type = pq_glsl_type_enum(src + t_s, t_l);
        if (gl_type == 0) {
            continue;
        }
        size_t n_s = 0, n_l = 0;
        q = pq_read_ident(src, n, q, &n_s, &n_l);
        if (n_l == 0) {
            continue;
        }
        int32_t arr_sz = 1;
        size_t q2 = pq_skip_ws(src, n, q);
        if (q2 < n && src[q2] == '[') {
            q2++;
            int32_t v = 0;
            while (q2 < n && src[q2] >= '0' && src[q2] <= '9') {
                if (v < 100000000) {
                    v = v * 10 + (src[q2] - '0');
                }
                q2++;
            }
            if (v > 0) { arr_sz = v; }
        }
        if (out && count < max_out) {
            size_t cl = n_l < 127u ? n_l : 127u;
            memcpy(out[count].name, src + n_s, cl);
            out[count].name[cl] = '\0';
            out[count].type = gl_type;
            out[count].size = arr_sz;
        }
        count++;
        p = q;
    }
    return count;
}

static uint32_t pq_collect_program_decls(BridgeCtx *c, SwProgram *pr, int kind, PqActiveDecl *out, uint32_t cap) {
    PqActiveDecl local_buf[64];
    PqActiveDecl *buf = out ? out : local_buf;
    uint32_t buf_cap = out ? (cap < 64u ? cap : 64u) : 64u;
    uint32_t n = 0;
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    if (vs && vs->source) {
        n = pq_scan_decls(vs->source, vs->source_len, kind, buf, buf_cap);
        if (n > buf_cap) {
            n = buf_cap;
        }
    }
    if (kind != 0) {
        SwShader *fs = webgl_internal_sw_find_shader(c, pr->fs_id);
        if (fs && fs->source) {
            PqActiveDecl fs_decls[64];
            uint32_t fn = pq_scan_decls(fs->source, fs->source_len, kind, fs_decls, 64u);
            if (fn > 64u) {
                fn = 64u;
            }
            for (uint32_t i = 0; i < fn; i++) {
                int dup = 0;
                for (uint32_t j = 0; j < n; j++) {
                    if (strcmp(buf[j].name, fs_decls[i].name) == 0) {
                        dup = 1;
                        break;
                    }
                }
                if (!dup && n < buf_cap) {
                    buf[n] = fs_decls[i];
                    n++;
                }
            }
        }
    }
    return n;
}

// ---- Query & Introspection Exports -----------------------------------------

int32_t webgl_bridge_get_integerv(uint32_t handle, uint32_t pname, WebGlIntsRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_ints_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glGetIntegerv(pname, dst.data);
        return 1;
    }
    if (pname == WEBGL_GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT) {
        dst.data[0] = 16;
        return 1;
    }
    if (pname == WEBGL_GL_GPU_DISJOINT_EXT) {
        dst.data[0] = 0;
        return 1;
    }
    return 0;
}

int32_t webgl_bridge_get_integer64v(uint32_t handle, uint32_t pname, WebGlI64sRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_i64s_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glGetInteger64v) {
        c->gl.glGetInteger64v(pname, dst.data);
        return 1;
    }
    return 0;
}

int32_t webgl_bridge_get_floatv(uint32_t handle, uint32_t pname, WebGlFloatsRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_floats_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glGetFloatv(pname, dst.data);
        return 1;
    }
    if (pname == PQ_GL_ALIASED_POINT_SIZE_RANGE && dst.len >= 2) {
        dst.data[0] = 1.0f;
        dst.data[1] = 64.0f;
        return 2;
    }
    if (pname == PQ_GL_ALIASED_LINE_WIDTH_RANGE && dst.len >= 2) {
        dst.data[0] = 1.0f;
        dst.data[1] = 1.0f;
        return 2;
    }
    if (pname == PQ_GL_MAX_TEXTURE_LOD_BIAS) {
        dst.data[0] = 2.0f;
        return 1;
    }
    if (pname == WEBGL_GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT) {
        dst.data[0] = 16.0f;
        return 1;
    }
    return 0;
}

static int32_t pq_format_webgl_prefixed_str(const char *prefix, const char *inner, WebGlBytesRw dst) {
    char tmp[512];
    size_t plen = strlen(prefix);
    size_t ilen = inner ? strlen(inner) : 0u;
    size_t pos = 0;
    if (plen >= sizeof(tmp) - 4u) {
        return 0;
    }
    memcpy(tmp, prefix, plen);
    pos = plen;
    tmp[pos++] = ' ';
    tmp[pos++] = '(';
    if (ilen > 0u) {
        size_t max_in = sizeof(tmp) - pos - 2u;
        if (ilen > max_in) {
            ilen = max_in;
        }
        memcpy(tmp + pos, inner, ilen);
        pos += ilen;
    }
    tmp[pos++] = ')';
    tmp[pos] = '\0';
    return webgl_internal_copy_str_to_slice(tmp, dst);
}

int32_t webgl_bridge_get_string(uint32_t handle, uint32_t pname, WebGlBytesRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    int is_v1 = (c->webgl_version == 1u);
    if (webgl_internal_is_angle_ctx(c)) {
        uint32_t gl_name = pname;
        if (pname == PQ_GL_UNMASKED_VENDOR_WEBGL) { gl_name = WEBGL_GL_VENDOR; }
        else if (pname == PQ_GL_UNMASKED_RENDERER_WEBGL) { gl_name = WEBGL_GL_RENDERER; }
        const uint8_t *s = c->gl.glGetString(gl_name);
        if (!s) {
            return 0;
        }
        if (pname == WEBGL_GL_VERSION) {
            return pq_format_webgl_prefixed_str(is_v1 ? "WebGL 1.0" : "WebGL 2.0", (const char *)s, dst);
        }
        if (pname == PQ_GL_SHADING_LANGUAGE_VERSION) {
            return pq_format_webgl_prefixed_str(
                is_v1 ? "WebGL GLSL ES 1.00" : "WebGL GLSL ES 3.00",
                (const char *)s,
                dst
            );
        }
        return webgl_internal_copy_str_to_slice((const char *)s, dst);
    }
    if (pname == WEBGL_GL_VENDOR || pname == PQ_GL_UNMASKED_VENDOR_WEBGL) {
        return webgl_internal_copy_str_to_slice("goose-webgl", dst);
    }
    if (pname == WEBGL_GL_RENDERER || pname == PQ_GL_UNMASKED_RENDERER_WEBGL) {
        return webgl_internal_copy_str_to_slice("goose-webgl SoftwareNull", dst);
    }
    if (pname == WEBGL_GL_VERSION) {
        return webgl_internal_copy_str_to_slice(
            is_v1 ? "WebGL 1.0 (goose-webgl SoftwareNull)" : "WebGL 2.0 (goose-webgl SoftwareNull)",
            dst
        );
    }
    if (pname == PQ_GL_SHADING_LANGUAGE_VERSION) {
        return webgl_internal_copy_str_to_slice(
            is_v1 ? "WebGL GLSL ES 1.00 (goose-webgl SoftwareNull)" : "WebGL GLSL ES 3.00 (goose-webgl SoftwareNull)",
            dst
        );
    }
    return 0;
}

int32_t webgl_bridge_get_framebuffer_attachment_param(
    uint32_t handle,
    uint32_t target,
    uint32_t attachment,
    uint32_t pname
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return 0;
    }
    WebGlInt val = 0;
    WebGlEnum real_target = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) ? WEBGL_GL_FRAMEBUFFER : target;
    WebGlEnum real_att = attachment;
    uint32_t bound_fbo = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    if (bound_fbo == 0u) {
        if (attachment == PQ_GL_BACK) { real_att = WEBGL_GL_COLOR_ATTACHMENT0; }
        else if (attachment == PQ_GL_DEPTH) { real_att = WEBGL_GL_DEPTH_ATTACHMENT; }
        else if (attachment == PQ_GL_STENCIL) { real_att = WEBGL_GL_STENCIL_ATTACHMENT; }
    } else if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && attachment == WEBGL_GL_DEPTH_STENCIL_ATTACHMENT) {
        real_att = WEBGL_GL_DEPTH_ATTACHMENT;
    }
    c->gl.glGetFramebufferAttachmentParameteriv(real_target, real_att, pname, &val);
    return val;
}

int32_t webgl_bridge_get_shader_iv(uint32_t handle, uint32_t shader_id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || shader_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt val = 0;
        c->gl.glGetShaderiv(shader_id, pname, &val);
        return val;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, shader_id);
    if (!sh) {
        return 0;
    }
    if (pname == WEBGL_GL_INFO_LOG_LENGTH) {
        size_t len = strlen(sh->info_log);
        return len > 0 ? (int32_t)(len + 1u) : 0;
    }
    if (pname == WEBGL_GL_COMPLETION_STATUS_KHR) {
        return 1;
    }
    return 0;
}

int32_t webgl_bridge_get_shader_precision_format(
    uint32_t handle,
    uint32_t shader_type,
    uint32_t precision_type,
    int32_t *out_min,
    int32_t *out_max,
    int32_t *out_prec
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !out_min || !out_max || !out_prec) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt range[2] = {0, 0};
        WebGlInt prec = 0;
        c->gl.glGetShaderPrecisionFormat(shader_type, precision_type, range, &prec);
        *out_min = range[0];
        *out_max = range[1];
        *out_prec = prec;
        return 1;
    }
    if (precision_type == PQ_GL_HIGH_FLOAT) { *out_min = 127; *out_max = 127; *out_prec = 23; }
    else if (precision_type == PQ_GL_MEDIUM_FLOAT || precision_type == PQ_GL_LOW_FLOAT) { *out_min = 15; *out_max = 15; *out_prec = 10; }
    else if (precision_type == PQ_GL_HIGH_INT) { *out_min = 31; *out_max = 30; *out_prec = 0; }
    else if (precision_type == PQ_GL_MEDIUM_INT) { *out_min = 15; *out_max = 14; *out_prec = 0; }
    else if (precision_type == PQ_GL_LOW_INT) { *out_min = 8; *out_max = 7; *out_prec = 0; }
    else { return 0; }
    return 1;
}

int32_t webgl_bridge_get_shader_source_chunk(
    uint32_t     handle,
    uint32_t     shader_id,
    uint32_t     offset,
    WebGlBytesRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || shader_id == 0 || !webgl_internal_bytes_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt total = 0;
        c->gl.glGetShaderiv(shader_id, 0x8B88u /* GL_SHADER_SOURCE_LENGTH */, &total);
        if (total <= 1 || (uint32_t)(total - 1) <= offset) {
            return 0;
        }
        char *tmp = (char *)malloc((size_t)total);
        if (!tmp) {
            return 0;
        }
        WebGlSizei out_len = 0;
        c->gl.glGetShaderSource(shader_id, (WebGlSizei)total, &out_len, tmp);
        int32_t copied = 0;
        if (out_len > 0 && (uint32_t)out_len > offset) {
            size_t avail = (size_t)out_len - (size_t)offset;
            size_t n = avail < (size_t)dst.len ? avail : (size_t)dst.len;
            memcpy(dst.data, tmp + offset, n);
            copied = (int32_t)n;
        }
        free(tmp);
        return copied;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, shader_id);
    if (!sh || !sh->source || offset >= sh->source_len) {
        return 0;
    }
    size_t avail = sh->source_len - (size_t)offset;
    size_t n = avail < (size_t)dst.len ? avail : (size_t)dst.len;
    memcpy(dst.data, sh->source + offset, n);
    return (int32_t)n;
}

int32_t webgl_bridge_get_program_iv(uint32_t handle, uint32_t prog_id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt val = 0;
        c->gl.glGetProgramiv(prog_id, pname, &val);
        return val;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    if (pname == WEBGL_GL_INFO_LOG_LENGTH) {
        size_t len = strlen(pr->info_log);
        return len > 0 ? (int32_t)(len + 1u) : 0;
    }
    if (pname == WEBGL_GL_COMPLETION_STATUS_KHR) {
        return 1;
    }
    if (!pr->link_ok) {
        return 0;
    }
    if (pname == PQ_GL_ACTIVE_ATTRIBUTES) {
        return (int32_t)pq_collect_program_decls(c, pr, 0, NULL, 64u);
    }
    if (pname == PQ_GL_ACTIVE_UNIFORMS) {
        return (int32_t)pq_collect_program_decls(c, pr, 1, NULL, 64u);
    }
    if (pname == PQ_GL_ACTIVE_UNIFORM_BLOCKS) {
        return (int32_t)pq_collect_program_decls(c, pr, 2, NULL, 64u);
    }
    return 0;
}

int32_t webgl_bridge_get_active_attrib(
    uint32_t     handle,
    uint32_t     prog_id,
    uint32_t     index,
    int32_t     *out_size,
    uint32_t    *out_type,
    WebGlBytesRw dst_name
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !out_size || !out_type || !webgl_internal_bytes_rw_valid(dst_name) || dst_name.len <= 0) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlSizei len = 0;
        WebGlInt sz = 0;
        WebGlEnum tp = 0;
        c->gl.glGetActiveAttrib(prog_id, index, (WebGlSizei)dst_name.len, &len, &sz, &tp, (char *)dst_name.data);
        if (len <= 0) {
            return -1;
        }
        *out_size = sz;
        *out_type = tp;
        return len;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    PqActiveDecl decls[64];
    uint32_t n = pq_collect_program_decls(c, pr, 0, decls, 64u);
    if (index >= n || index >= 64u) {
        return -1;
    }
    *out_size = decls[index].size;
    *out_type = decls[index].type;
    return webgl_internal_copy_str_to_slice(decls[index].name, dst_name);
}

int32_t webgl_bridge_get_active_uniform(
    uint32_t     handle,
    uint32_t     prog_id,
    uint32_t     index,
    int32_t     *out_size,
    uint32_t    *out_type,
    WebGlBytesRw dst_name
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !out_size || !out_type || !webgl_internal_bytes_rw_valid(dst_name) || dst_name.len <= 0) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlSizei len = 0;
        WebGlInt sz = 0;
        WebGlEnum tp = 0;
        c->gl.glGetActiveUniform(prog_id, index, (WebGlSizei)dst_name.len, &len, &sz, &tp, (char *)dst_name.data);
        if (len <= 0) {
            return -1;
        }
        *out_size = sz;
        *out_type = tp;
        return len;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    PqActiveDecl decls[64];
    uint32_t n = pq_collect_program_decls(c, pr, 1, decls, 64u);
    if (index >= n || index >= 64u) {
        return -1;
    }
    *out_size = decls[index].size;
    *out_type = decls[index].type;
    return webgl_internal_copy_str_to_slice(decls[index].name, dst_name);
}

int32_t webgl_bridge_get_uniform_fv(uint32_t handle, uint32_t prog_id, int32_t loc, WebGlFloatsRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || loc < 0 || !webgl_internal_floats_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    memset(dst.data, 0, (size_t)dst.len * sizeof(float));
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlFloat tmp[16] = {0};
        c->gl.glGetUniformfv(prog_id, loc, tmp);
        size_t n = (size_t)dst.len < 16u ? (size_t)dst.len : 16u;
        memcpy(dst.data, tmp, n * sizeof(float));
    }
    return 1;
}

int32_t webgl_bridge_get_uniform_iv(uint32_t handle, uint32_t prog_id, int32_t loc, WebGlIntsRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || loc < 0 || !webgl_internal_ints_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    memset(dst.data, 0, (size_t)dst.len * sizeof(int32_t));
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt tmp[4] = {0};
        c->gl.glGetUniformiv(prog_id, loc, tmp);
        size_t n = (size_t)dst.len < 4u ? (size_t)dst.len : 4u;
        memcpy(dst.data, tmp, n * sizeof(int32_t));
    }
    return 1;
}

int32_t webgl_bridge_get_uniform_uiv(uint32_t handle, uint32_t prog_id, int32_t loc, WebGlUintsRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || loc < 0 || !webgl_internal_uints_rw_valid(dst) || dst.len <= 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c) && !c->gl.glGetUniformuiv) {
        return 0;
    }
    memset(dst.data, 0, (size_t)dst.len * sizeof(uint32_t));
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint tmp[4] = {0};
        c->gl.glGetUniformuiv(prog_id, loc, tmp);
        size_t n = (size_t)dst.len < 4u ? (size_t)dst.len : 4u;
        memcpy(dst.data, tmp, n * sizeof(uint32_t));
    }
    return 1;
}
