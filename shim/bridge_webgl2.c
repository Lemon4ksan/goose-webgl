// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/bridge_webgl2.c - C11 ANGLE GLES 3.0 + deterministic SoftwareNull
// bridge for WebGL 2.0 buffer copy/readback, indexed bindings, UBOs,
// frag data, instanced/integer vertex attribs, drawRangeElements, queries,
// fence sync objects, and transform feedback.

#include "angle_bridge_internal.h"

// Local WebGL 2.0 / GLES 3.0 enum constants not already in angle_bridge_internal.h
#define W2_GL_INVALID_INDEX                             0xFFFFFFFFu
#define W2_GL_ACTIVE_UNIFORMS                           0x8B86u
#define W2_GL_ACTIVE_UNIFORM_BLOCKS                     0x8A36u
#define W2_GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT           0x8A34u
#define W2_GL_TRANSFORM_FEEDBACK_VARYINGS               0x8C83u

#define W2_GL_UNIFORM_TYPE                              0x8A37u
#define W2_GL_UNIFORM_SIZE                              0x8A38u
#define W2_GL_UNIFORM_BLOCK_INDEX                       0x8A3Au
#define W2_GL_UNIFORM_OFFSET                            0x8A3Bu
#define W2_GL_UNIFORM_ARRAY_STRIDE                      0x8A3Cu
#define W2_GL_UNIFORM_MATRIX_STRIDE                     0x8A3Du
#define W2_GL_UNIFORM_IS_ROW_MAJOR                      0x8A3Eu
#define W2_GL_UNIFORM_BLOCK_BINDING                     0x8A3Fu
#define W2_GL_UNIFORM_BLOCK_DATA_SIZE                   0x8A40u
#define W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS             0x8A42u
#define W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES      0x8A43u
#define W2_GL_UNIFORM_BLOCK_REF_BY_VS                   0x8A44u
#define W2_GL_UNIFORM_BLOCK_REF_BY_FS                   0x8A46u

#define W2_GL_FLOAT_VEC2                                0x8B50u
#define W2_GL_FLOAT_VEC3                                0x8B51u
#define W2_GL_FLOAT_VEC4                                0x8B52u
#define W2_GL_INT_VEC2                                  0x8B53u
#define W2_GL_INT_VEC3                                  0x8B54u
#define W2_GL_INT_VEC4                                  0x8B55u
#define W2_GL_BOOL                                      0x8B56u
#define W2_GL_BOOL_VEC2                                 0x8B57u
#define W2_GL_BOOL_VEC3                                 0x8B58u
#define W2_GL_BOOL_VEC4                                 0x8B59u
#define W2_GL_FLOAT_MAT2                                0x8B5Au
#define W2_GL_FLOAT_MAT3                                0x8B5Bu
#define W2_GL_FLOAT_MAT4                                0x8B5Cu
#define W2_GL_SAMPLER_2D                                0x8B5Eu
#define W2_GL_SAMPLER_3D                                0x8B5Fu
#define W2_GL_SAMPLER_CUBE                              0x8B60u
#define W2_GL_FLOAT_MAT2X3                              0x8B65u
#define W2_GL_FLOAT_MAT2X4                              0x8B66u
#define W2_GL_FLOAT_MAT3X2                              0x8B67u
#define W2_GL_FLOAT_MAT3X4                              0x8B68u
#define W2_GL_FLOAT_MAT4X2                              0x8B69u
#define W2_GL_FLOAT_MAT4X3                              0x8B6Au
#define W2_GL_SAMPLER_2D_ARRAY                          0x8DC1u
#define W2_GL_UNSIGNED_INT_VEC2                         0x8DC6u
#define W2_GL_UNSIGNED_INT_VEC3                         0x8DC7u
#define W2_GL_UNSIGNED_INT_VEC4                         0x8DC8u

#define W2_GL_QUERY_RESULT                              0x8866u
#define W2_GL_QUERY_RESULT_AVAILABLE                    0x8867u
#define W2_GL_OBJECT_TYPE                               0x9112u
#define W2_GL_SYNC_CONDITION                            0x9113u
#define W2_GL_SYNC_STATUS                               0x9114u
#define W2_GL_SYNC_FLAGS                                0x9115u
#define W2_GL_SYNC_FENCE                                0x9116u
#define W2_GL_WAIT_FAILED                               0x911Du

#define W2_SW_MAX_BLOCKS                                16u
#define W2_SW_MAX_UNIFORMS                              64u
#define W2_SW_IDENT_CAP                                 64u
#define W2_SW_UBO_BIND_SLOTS                            128u
#define W2_MAX_PACKED_NAMES                             64u

int webgl_bridge_webgl2_ready(void) {
    return 1;
}

// ============================================================================
// SoftwareNull UBO binding table (keyed by generational ctx handle + prog_id)
// ============================================================================

typedef struct {
    int      used;
    uint32_t ctx_handle;
    uint32_t prog_id;
    uint32_t block_index;
    uint32_t binding;
} SwUboBindingEntry;

// Quirk(sw_ubo_global_table): SoftwareNull UBO block bindings live in a shared
// global array keyed by ctx_handle with round-robin eviction across contexts;
// latent risk: one context can evict another context's UBO binding entries.
// Cost: multi-context SoftwareNull tests lose UBO bindings under slot pressure.
static SwUboBindingEntry g_sw_ubo_bindings[W2_SW_UBO_BIND_SLOTS];
static uint32_t          g_sw_ubo_next_evict = 0u;

static void sw_set_ubo_binding(uint32_t ctx_handle, uint32_t prog_id, uint32_t block_idx, uint32_t binding) {
    uint32_t free_idx = W2_SW_UBO_BIND_SLOTS;
    for (uint32_t i = 0; i < W2_SW_UBO_BIND_SLOTS; i++) {
        SwUboBindingEntry *e = &g_sw_ubo_bindings[i];
        if (e->used && e->ctx_handle == ctx_handle && e->prog_id == prog_id && e->block_index == block_idx) {
            e->binding = binding;
            return;
        }
        if (!e->used && free_idx == W2_SW_UBO_BIND_SLOTS) {
            free_idx = i;
        }
    }
    uint32_t dst = (free_idx < W2_SW_UBO_BIND_SLOTS) ? free_idx : (g_sw_ubo_next_evict++ % W2_SW_UBO_BIND_SLOTS);
    g_sw_ubo_bindings[dst].used = 1;
    g_sw_ubo_bindings[dst].ctx_handle = ctx_handle;
    g_sw_ubo_bindings[dst].prog_id = prog_id;
    g_sw_ubo_bindings[dst].block_index = block_idx;
    g_sw_ubo_bindings[dst].binding = binding;
}

static uint32_t sw_get_ubo_binding(uint32_t ctx_handle, uint32_t prog_id, uint32_t block_idx) {
    for (uint32_t i = 0; i < W2_SW_UBO_BIND_SLOTS; i++) {
        const SwUboBindingEntry *e = &g_sw_ubo_bindings[i];
        if (e->used && e->ctx_handle == ctx_handle && e->prog_id == prog_id && e->block_index == block_idx) {
            return e->binding;
        }
    }
    return 0u;
}

// ============================================================================
// Deterministic GLSL ES 3.00 introspector for SoftwareNull
// ============================================================================

typedef struct {
    char     name[W2_SW_IDENT_CAP];
    uint32_t gl_type;
    int32_t  array_size;
    int32_t  block_index;
    int32_t  offset;
    int32_t  array_stride;
    int32_t  matrix_stride;
} SwParsedUniform;

typedef struct {
    char     name[W2_SW_IDENT_CAP];
    int32_t  data_size;
    int32_t  ref_vs;
    int32_t  ref_fs;
    uint32_t uniform_count;
    uint32_t uniform_indices[W2_SW_MAX_UNIFORMS];
} SwParsedBlock;

typedef struct {
    SwParsedBlock   blocks[W2_SW_MAX_BLOCKS];
    uint32_t        block_count;
    SwParsedUniform uniforms[W2_SW_MAX_UNIFORMS];
    uint32_t        uniform_count;
} SwProgIntrospect;

typedef struct {
    const char *glsl_name;
    uint32_t    gl_type;
    int32_t     byte_size;
    int32_t     align;
    int32_t     mat_stride;
} GlslTypeDesc;

static const GlslTypeDesc kGlslTypes[] = {
    {"float",          WEBGL_GL_FLOAT,            4,  4,  0},
    {"vec2",           W2_GL_FLOAT_VEC2,          8,  8,  0},
    {"vec3",           W2_GL_FLOAT_VEC3,         12, 16,  0},
    {"vec4",           W2_GL_FLOAT_VEC4,         16, 16,  0},
    {"int",            WEBGL_GL_INT,              4,  4,  0},
    {"ivec2",          W2_GL_INT_VEC2,            8,  8,  0},
    {"ivec3",          W2_GL_INT_VEC3,           12, 16,  0},
    {"ivec4",          W2_GL_INT_VEC4,           16, 16,  0},
    {"uint",           WEBGL_GL_UNSIGNED_INT,     4,  4,  0},
    {"uvec2",          W2_GL_UNSIGNED_INT_VEC2,   8,  8,  0},
    {"uvec3",          W2_GL_UNSIGNED_INT_VEC3,  12, 16,  0},
    {"uvec4",          W2_GL_UNSIGNED_INT_VEC4,  16, 16,  0},
    {"bool",           W2_GL_BOOL,                4,  4,  0},
    {"bvec2",          W2_GL_BOOL_VEC2,           8,  8,  0},
    {"bvec3",          W2_GL_BOOL_VEC3,          12, 16,  0},
    {"bvec4",          W2_GL_BOOL_VEC4,          16, 16,  0},
    {"mat2",           W2_GL_FLOAT_MAT2,         32, 16, 16},
    {"mat3",           W2_GL_FLOAT_MAT3,         48, 16, 16},
    {"mat4",           W2_GL_FLOAT_MAT4,         64, 16, 16},
    {"mat2x3",         W2_GL_FLOAT_MAT2X3,       32, 16, 16},
    {"mat2x4",         W2_GL_FLOAT_MAT2X4,       32, 16, 16},
    {"mat3x2",         W2_GL_FLOAT_MAT3X2,       48, 16, 16},
    {"mat3x4",         W2_GL_FLOAT_MAT3X4,       48, 16, 16},
    {"mat4x2",         W2_GL_FLOAT_MAT4X2,       64, 16, 16},
    {"mat4x3",         W2_GL_FLOAT_MAT4X3,       64, 16, 16},
    {"sampler2D",      W2_GL_SAMPLER_2D,          4,  4,  0},
    {"sampler3D",      W2_GL_SAMPLER_3D,          4,  4,  0},
    {"samplerCube",    W2_GL_SAMPLER_CUBE,        4,  4,  0},
    {"sampler2DArray", W2_GL_SAMPLER_2D_ARRAY,    4,  4,  0},
};

static const GlslTypeDesc *lookup_glsl_type(const char *name) {
    size_t n = sizeof(kGlslTypes) / sizeof(kGlslTypes[0]);
    for (size_t i = 0; i < n; i++) {
        if (strcmp(kGlslTypes[i].glsl_name, name) == 0) {
            return &kGlslTypes[i];
        }
    }
    return NULL;
}

static int w2_is_ident_start(char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
}

static int w2_is_ident_cont(char c) {
    return w2_is_ident_start(c) || (c >= '0' && c <= '9');
}

static int w2_is_space(char c) {
    return c == ' ' || c == '\t' || c == '\r' || c == '\n';
}

static int w2_is_qualifier(const char *tok) {
    return strcmp(tok, "lowp") == 0 || strcmp(tok, "mediump") == 0 ||
           strcmp(tok, "highp") == 0 || strcmp(tok, "flat") == 0 ||
           strcmp(tok, "smooth") == 0 || strcmp(tok, "centroid") == 0 ||
           strcmp(tok, "invariant") == 0;
}

static void w2_skip_ws(const char *s, size_t len, size_t *pos) {
    while (*pos < len) {
        char c = s[*pos];
        if (w2_is_space(c)) {
            (*pos)++;
            continue;
        }
        if (c == '/' && *pos + 1 < len && s[*pos + 1] == '/') {
            *pos += 2;
            while (*pos < len && s[*pos] != '\n') {
                (*pos)++;
            }
            continue;
        }
        if (c == '/' && *pos + 1 < len && s[*pos + 1] == '*') {
            *pos += 2;
            while (*pos + 1 < len && !(s[*pos] == '*' && s[*pos + 1] == '/')) {
                (*pos)++;
            }
            if (*pos + 1 < len) {
                *pos += 2;
            }
            continue;
        }
        if (c == '#') {
            while (*pos < len && s[*pos] != '\n') {
                (*pos)++;
            }
            continue;
        }
        break;
    }
}

static int w2_read_ident(const char *s, size_t len, size_t *pos, char *out, size_t cap) {
    w2_skip_ws(s, len, pos);
    if (*pos >= len || !w2_is_ident_start(s[*pos])) {
        if (cap > 0) {
            out[0] = '\0';
        }
        return 0;
    }
    size_t n = 0;
    while (*pos < len && w2_is_ident_cont(s[*pos])) {
        if (n + 1 < cap) {
            out[n++] = s[*pos];
        }
        (*pos)++;
    }
    out[n] = '\0';
    return 1;
}

static int32_t w2_read_optional_array_size(const char *s, size_t len, size_t *pos) {
    w2_skip_ws(s, len, pos);
    if (*pos >= len || s[*pos] != '[') {
        return 1;
    }
    (*pos)++;
    w2_skip_ws(s, len, pos);
    int32_t val = 0;
    while (*pos < len && s[*pos] >= '0' && s[*pos] <= '9') {
        if (val < 100000) {
            val = val * 10 + (int32_t)(s[*pos] - '0');
        }
        (*pos)++;
    }
    while (*pos < len && s[*pos] != ']') {
        (*pos)++;
    }
    if (*pos < len && s[*pos] == ']') {
        (*pos)++;
    }
    return val > 0 ? val : 1;
}

static void w2_skip_to_semi(const char *s, size_t len, size_t *pos) {
    while (*pos < len && s[*pos] != ';') {
        (*pos)++;
    }
    if (*pos < len && s[*pos] == ';') {
        (*pos)++;
    }
}

static int64_t w2_align_up64(int64_t v, int64_t align) {
    if (align <= 1) {
        return v;
    }
    int64_t rem = v % align;
    return rem == 0 ? v : (v + (align - rem));
}

static int32_t sw_clamp_i32(int64_t v) {
    if (v < 0) {
        return 0;
    }
    if (v > 0x3FFFFFFF) {
        return 0x3FFFFFFF;
    }
    return (int32_t)v;
}

static void w2_copy_cstr(char *dst, size_t cap, const char *src) {
    if (!dst || cap == 0) {
        return;
    }
    if (!src) {
        dst[0] = '\0';
        return;
    }
    size_t n = strlen(src);
    if (n >= cap) {
        n = cap - 1u;
    }
    if (n > 0) {
        memcpy(dst, src, n);
    }
    dst[n] = '\0';
}

static int32_t sw_find_or_add_block(SwProgIntrospect *out, const char *name, int is_vs) {
    for (uint32_t i = 0; i < out->block_count; i++) {
        if (strcmp(out->blocks[i].name, name) == 0) {
            if (is_vs) { out->blocks[i].ref_vs = 1; }
            else       { out->blocks[i].ref_fs = 1; }
            return (int32_t)i;
        }
    }
    if (out->block_count >= W2_SW_MAX_BLOCKS) {
        return -1;
    }
    uint32_t idx = out->block_count++;
    SwParsedBlock *b = &out->blocks[idx];
    memset(b, 0, sizeof(*b));
    w2_copy_cstr(b->name, sizeof(b->name), name);
    b->ref_vs = is_vs ? 1 : 0;
    b->ref_fs = is_vs ? 0 : 1;
    return (int32_t)idx;
}

static int32_t sw_find_uniform(const SwProgIntrospect *out, const char *name) {
    for (uint32_t i = 0; i < out->uniform_count; i++) {
        if (strcmp(out->uniforms[i].name, name) == 0) {
            return (int32_t)i;
        }
    }
    const char *dot = strchr(name, '.');
    if (dot && dot > name && dot[1] != '\0') {
        size_t blen = (size_t)(dot - name);
        const char *member = dot + 1;
        for (uint32_t i = 0; i < out->uniform_count; i++) {
            int32_t bi = out->uniforms[i].block_index;
            if (bi >= 0 && (uint32_t)bi < out->block_count &&
                strlen(out->blocks[bi].name) == blen &&
                memcmp(out->blocks[bi].name, name, blen) == 0 &&
                strcmp(out->uniforms[i].name, member) == 0) {
                return (int32_t)i;
            }
        }
    }
    return -1;
}

static void sw_parse_ubo_body(
    SwProgIntrospect *out,
    int32_t           block_idx,
    const char       *s,
    size_t            len,
    size_t           *pos
) {
    int64_t cur_off = 0;
    while (*pos < len) {
        w2_skip_ws(s, len, pos);
        if (*pos >= len || s[*pos] == '}') {
            break;
        }
        char tok[W2_SW_IDENT_CAP];
        if (!w2_read_ident(s, len, pos, tok, sizeof(tok))) {
            (*pos)++;
            continue;
        }
        while (w2_is_qualifier(tok)) {
            if (!w2_read_ident(s, len, pos, tok, sizeof(tok))) {
                break;
            }
        }
        const GlslTypeDesc *td = lookup_glsl_type(tok);
        char mname[W2_SW_IDENT_CAP];
        if (!td || !w2_read_ident(s, len, pos, mname, sizeof(mname))) {
            w2_skip_to_semi(s, len, pos);
            continue;
        }
        int32_t arr_sz = w2_read_optional_array_size(s, len, pos);
        w2_skip_to_semi(s, len, pos);

        int64_t align = arr_sz > 1 ? 16 : (int64_t)td->align;
        int64_t arr_stride = arr_sz > 1 ? w2_align_up64((int64_t)td->byte_size, 16) : 0;
        cur_off = w2_align_up64(cur_off, align);

        if (block_idx >= 0 && sw_find_uniform(out, mname) < 0 && out->uniform_count < W2_SW_MAX_UNIFORMS) {
            uint32_t uidx = out->uniform_count++;
            SwParsedUniform *u = &out->uniforms[uidx];
            memset(u, 0, sizeof(*u));
            w2_copy_cstr(u->name, sizeof(u->name), mname);
            u->gl_type = td->gl_type;
            u->array_size = arr_sz;
            u->block_index = block_idx;
            u->offset = sw_clamp_i32(cur_off);
            u->array_stride = sw_clamp_i32(arr_stride);
            u->matrix_stride = td->mat_stride;
            SwParsedBlock *blk = &out->blocks[block_idx];
            if (blk->uniform_count < W2_SW_MAX_UNIFORMS) {
                blk->uniform_indices[blk->uniform_count++] = uidx;
            }
        }
        int64_t step = (arr_sz > 1) ? (arr_stride * (int64_t)arr_sz) : (int64_t)td->byte_size;
        cur_off = (cur_off + step > 0x3FFFFFFF) ? 0x3FFFFFFF : (cur_off + step);
    }
    if (*pos < len && s[*pos] == '}') {
        (*pos)++;
    }
    w2_skip_to_semi(s, len, pos);
    if (block_idx >= 0 && out->blocks[block_idx].data_size == 0) {
        int32_t total = sw_clamp_i32(w2_align_up64(cur_off, 16));
        out->blocks[block_idx].data_size = total > 0 ? total : 16;
    }
}

static void sw_scan_shader_uniforms(SwProgIntrospect *out, const char *s, size_t len, int is_vs) {
    if (!s || len == 0) {
        return;
    }
    size_t pos = 0;
    int depth = 0;
    while (pos < len) {
        w2_skip_ws(s, len, &pos);
        if (pos >= len) {
            break;
        }
        if (s[pos] == '{') {
            depth++;
            pos++;
            continue;
        }
        if (s[pos] == '}') {
            if (depth > 0) {
                depth--;
            }
            pos++;
            continue;
        }
        if (!w2_is_ident_start(s[pos])) {
            pos++;
            continue;
        }
        char tok[W2_SW_IDENT_CAP];
        w2_read_ident(s, len, &pos, tok, sizeof(tok));
        if (depth != 0 || strcmp(tok, "uniform") != 0) {
            continue;
        }
        char first[W2_SW_IDENT_CAP];
        if (!w2_read_ident(s, len, &pos, first, sizeof(first))) {
            continue;
        }
        while (w2_is_qualifier(first)) {
            if (!w2_read_ident(s, len, &pos, first, sizeof(first))) {
                first[0] = '\0';
                break;
            }
        }
        if (first[0] == '\0') {
            continue;
        }
        w2_skip_ws(s, len, &pos);
        if (pos < len && s[pos] == '{') {
            pos++;
            int32_t bidx = sw_find_or_add_block(out, first, is_vs);
            sw_parse_ubo_body(out, bidx, s, len, &pos);
            continue;
        }
        const GlslTypeDesc *td = lookup_glsl_type(first);
        char uname[W2_SW_IDENT_CAP];
        if (td && w2_read_ident(s, len, &pos, uname, sizeof(uname))) {
            int32_t arr_sz = w2_read_optional_array_size(s, len, &pos);
            if (sw_find_uniform(out, uname) < 0 && out->uniform_count < W2_SW_MAX_UNIFORMS) {
                SwParsedUniform *u = &out->uniforms[out->uniform_count++];
                memset(u, 0, sizeof(*u));
                w2_copy_cstr(u->name, sizeof(u->name), uname);
                u->gl_type = td->gl_type;
                u->array_size = arr_sz;
                u->block_index = -1;
                u->offset = -1;
                u->array_stride = -1;
                u->matrix_stride = -1;
            }
        }
        w2_skip_to_semi(s, len, &pos);
    }
}

static int sw_introspect_program(BridgeCtx *c, uint32_t prog_id, SwProgIntrospect *out) {
    memset(out, 0, sizeof(*out));
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return 0;
    }
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    SwShader *fs = webgl_internal_sw_find_shader(c, pr->fs_id);
    if (vs && vs->source) {
        sw_scan_shader_uniforms(out, vs->source, vs->source_len, 1);
    }
    if (fs && fs->source) {
        sw_scan_shader_uniforms(out, fs->source, fs->source_len, 0);
    }
    return 1;
}

static int32_t sw_parse_layout_location(const char *s, size_t len, size_t *pos) {
    w2_skip_ws(s, len, pos);
    if (*pos >= len || s[*pos] != '(') {
        return -1;
    }
    (*pos)++;
    int32_t loc = -1;
    while (*pos < len && s[*pos] != ')') {
        w2_skip_ws(s, len, pos);
        if (*pos >= len || s[*pos] == ')') {
            break;
        }
        if (w2_is_ident_start(s[*pos])) {
            char key[W2_SW_IDENT_CAP];
            w2_read_ident(s, len, pos, key, sizeof(key));
            if (strcmp(key, "location") == 0) {
                w2_skip_ws(s, len, pos);
                if (*pos < len && s[*pos] == '=') {
                    (*pos)++;
                    w2_skip_ws(s, len, pos);
                    int32_t v = 0;
                    int has_d = 0;
                    while (*pos < len && s[*pos] >= '0' && s[*pos] <= '9') {
                        has_d = 1;
                        if (v < 10000) {
                            v = v * 10 + (int32_t)(s[*pos] - '0');
                        }
                        (*pos)++;
                    }
                    if (has_d) {
                        loc = v;
                    }
                }
            }
        } else {
            (*pos)++;
        }
    }
    if (*pos < len && s[*pos] == ')') {
        (*pos)++;
    }
    return loc;
}

static int32_t sw_scan_frag_data_location(const char *s, size_t len, const char *target) {
    if (!s || len == 0 || !target || target[0] == '\0') {
        return -1;
    }
    size_t pos = 0;
    int depth = 0;
    int32_t pending_loc = -1;
    int32_t seq_idx = 0;
    while (pos < len) {
        w2_skip_ws(s, len, &pos);
        if (pos >= len) {
            break;
        }
        if (s[pos] == '{') {
            depth++;
            pending_loc = -1;
            pos++;
            continue;
        }
        if (s[pos] == '}') {
            if (depth > 0) {
                depth--;
            }
            pending_loc = -1;
            pos++;
            continue;
        }
        if (s[pos] == ';') {
            pending_loc = -1;
            pos++;
            continue;
        }
        if (!w2_is_ident_start(s[pos])) {
            pos++;
            continue;
        }
        char tok[W2_SW_IDENT_CAP];
        w2_read_ident(s, len, &pos, tok, sizeof(tok));
        if (depth != 0) {
            continue;
        }
        if (strcmp(tok, "layout") == 0) {
            pending_loc = sw_parse_layout_location(s, len, &pos);
            continue;
        }
        if (strcmp(tok, "out") != 0) {
            continue;
        }
        char tname[W2_SW_IDENT_CAP];
        if (!w2_read_ident(s, len, &pos, tname, sizeof(tname))) {
            pending_loc = -1;
            continue;
        }
        while (w2_is_qualifier(tname)) {
            if (!w2_read_ident(s, len, &pos, tname, sizeof(tname))) {
                tname[0] = '\0';
                break;
            }
        }
        char vname[W2_SW_IDENT_CAP];
        if (lookup_glsl_type(tname) && w2_read_ident(s, len, &pos, vname, sizeof(vname))) {
            int32_t loc = (pending_loc >= 0) ? pending_loc : seq_idx;
            if (strcmp(vname, target) == 0) {
                return loc;
            }
            seq_idx++;
        }
        pending_loc = -1;
        w2_skip_to_semi(s, len, &pos);
    }
    return -1;
}

static void sw_infer_vs_varying(
    const char *s,
    size_t      len,
    const char *vtarget,
    int32_t    *out_size,
    uint32_t   *out_type
) {
    *out_size = 1;
    *out_type = W2_GL_FLOAT_VEC4;
    if (strcmp(vtarget, "gl_PointSize") == 0) {
        *out_type = WEBGL_GL_FLOAT;
        return;
    }
    if (!s || len == 0) {
        return;
    }
    size_t pos = 0;
    int depth = 0;
    while (pos < len) {
        w2_skip_ws(s, len, &pos);
        if (pos >= len) {
            break;
        }
        if (s[pos] == '{') { depth++; pos++; continue; }
        if (s[pos] == '}') { if (depth > 0) { depth--; } pos++; continue; }
        if (!w2_is_ident_start(s[pos])) { pos++; continue; }
        char tok[W2_SW_IDENT_CAP];
        w2_read_ident(s, len, &pos, tok, sizeof(tok));
        if (depth != 0 || (strcmp(tok, "out") != 0 && strcmp(tok, "varying") != 0)) {
            continue;
        }
        char tname[W2_SW_IDENT_CAP];
        if (!w2_read_ident(s, len, &pos, tname, sizeof(tname))) {
            continue;
        }
        while (w2_is_qualifier(tname)) {
            if (!w2_read_ident(s, len, &pos, tname, sizeof(tname))) {
                tname[0] = '\0';
                break;
            }
        }
        const GlslTypeDesc *td = lookup_glsl_type(tname);
        char vname[W2_SW_IDENT_CAP];
        if (td && w2_read_ident(s, len, &pos, vname, sizeof(vname))) {
            int32_t arr_sz = w2_read_optional_array_size(s, len, &pos);
            if (strcmp(vname, vtarget) == 0) {
                *out_size = arr_sz;
                *out_type = td->gl_type;
                return;
            }
        }
        w2_skip_to_semi(s, len, &pos);
    }
}

static int unpack_nul_names(
    WebGlBytesRo  packed,
    int32_t       count,
    const char  **ptrs,
    int32_t       max_ptrs
) {
    if (count < 0 || count > max_ptrs || !webgl_internal_bytes_ro_valid(packed)) {
        return 0;
    }
    size_t pos = 0;
    size_t total = (size_t)packed.len;
    for (int32_t i = 0; i < count; i++) {
        if (pos >= total) {
            return 0;
        }
        ptrs[i] = (const char *)(packed.data + pos);
        const void *nul = memchr(packed.data + pos, 0, total - pos);
        if (!nul) {
            return 0;
        }
        pos = (size_t)((const uint8_t *)nul - packed.data) + 1u;
    }
    return 1;
}

// ============================================================================
// 1. Buffers & Indexed Bindings (WebGL 2.0)
// ============================================================================

void webgl_bridge_copy_buffer_sub_data(
    uint32_t handle,
    uint32_t read_target,
    uint32_t write_target,
    uint64_t read_offset,
    uint64_t write_offset,
    uint64_t size
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || size == 0) {
        return;
    }
    if (read_offset > (uint64_t)PTRDIFF_MAX || write_offset > (uint64_t)PTRDIFF_MAX ||
        size > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glCopyBufferSubData) {
            c->gl.glCopyBufferSubData(
                read_target,
                write_target,
                (WebGlIntptr)read_offset,
                (WebGlIntptr)write_offset,
                (WebGlSizeiptr)size
            );
        }
        return;
    }
    SwBuffer *rb = webgl_internal_sw_bound_buffer(c, read_target);
    SwBuffer *wb = webgl_internal_sw_bound_buffer(c, write_target);
    if (!rb || !wb || !rb->data || !wb->data) {
        return;
    }
    if (read_offset > (uint64_t)rb->byte_len || size > (uint64_t)rb->byte_len - read_offset) {
        return;
    }
    if (write_offset > (uint64_t)wb->byte_len || size > (uint64_t)wb->byte_len - write_offset) {
        return;
    }
    if (rb == wb) {
        uint64_t r_end = read_offset + size;
        uint64_t w_end = write_offset + size;
        if (!(r_end <= write_offset || w_end <= read_offset)) {
            return;
        }
    }
    memmove(wb->data + (size_t)write_offset, rb->data + (size_t)read_offset, (size_t)size);
}

int32_t webgl_bridge_get_buffer_sub_data(
    uint32_t     handle,
    uint32_t     target,
    uint64_t     src_byte_offset,
    WebGlBytesRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_rw_valid(dst)) {
        return 0;
    }
    if (dst.len == 0) {
        return 1;
    }
    if (src_byte_offset > (uint64_t)PTRDIFF_MAX || (uint64_t)dst.len > (uint64_t)PTRDIFF_MAX) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glMapBufferRange || !c->gl.glUnmapBuffer) {
            return 0;
        }
        const void *mapped = c->gl.glMapBufferRange(
            target,
            (WebGlIntptr)src_byte_offset,
            (WebGlSizeiptr)dst.len,
            WEBGL_GL_MAP_READ_BIT
        );
        if (!mapped) {
            return 0;
        }
        memcpy(dst.data, mapped, (size_t)dst.len);
        c->gl.glUnmapBuffer(target);
        return 1;
    }
    SwBuffer *buf = webgl_internal_sw_bound_buffer(c, target);
    if (!buf) {
        return 0;
    }
    if (src_byte_offset > (uint64_t)buf->byte_len ||
        (uint64_t)dst.len > (uint64_t)buf->byte_len - src_byte_offset) {
        return 0;
    }
    if (!buf->data) {
        memset(dst.data, 0, (size_t)dst.len);
        return 1;
    }
    memcpy(dst.data, buf->data + (size_t)src_byte_offset, (size_t)dst.len);
    return 1;
}

uint32_t webgl_bridge_get_ubo_alignment(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return 256u;
    }
    WebGlInt align = 256;
    c->gl.glGetIntegerv(W2_GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT, &align);
    return align > 0 ? (uint32_t)align : 256u;
}

void webgl_bridge_bind_buffer_base(uint32_t handle, uint32_t target, uint32_t index, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (target == WEBGL_GL_UNIFORM_BUFFER) {
        c->bound_uniform_buf = id;
    } else if (target == WEBGL_GL_TRANSFORM_FEEDBACK_BUFFER) {
        c->bound_tfb_buf = id;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glBindBufferBase) {
        c->gl.glBindBufferBase(target, index, id);
    }
}

void webgl_bridge_bind_buffer_range(
    uint32_t handle,
    uint32_t target,
    uint32_t index,
    uint32_t id,
    uint64_t offset,
    uint64_t size
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (offset > (uint64_t)PTRDIFF_MAX || size > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    if (target == WEBGL_GL_UNIFORM_BUFFER) {
        c->bound_uniform_buf = id;
    } else if (target == WEBGL_GL_TRANSFORM_FEEDBACK_BUFFER) {
        c->bound_tfb_buf = id;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glBindBufferRange) {
        c->gl.glBindBufferRange(target, index, id, (WebGlIntptr)offset, (WebGlSizeiptr)size);
    }
}

// ============================================================================
// 2. UBOs & FragData (WebGL 2.0)
// ============================================================================

int32_t webgl_bridge_get_uniform_indices(
    uint32_t      handle,
    uint32_t      prog_id,
    int32_t       count,
    WebGlBytesRo  packed_names,
    WebGlUintsRw  out_indices
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || count < 0 || !webgl_internal_uints_rw_valid(out_indices) ||
        out_indices.len < count) {
        return 0;
    }
    if (count == 0) {
        return 1;
    }
    const char *ptrs[W2_MAX_PACKED_NAMES];
    if (!unpack_nul_names(packed_names, count, ptrs, (int32_t)W2_MAX_PACKED_NAMES)) {
        return 0;
    }
    for (int32_t i = 0; i < count; i++) {
        out_indices.data[i] = W2_GL_INVALID_INDEX;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetUniformIndices) {
            return 0;
        }
        c->gl.glGetUniformIndices(prog_id, count, ptrs, out_indices.data);
        return 1;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info)) {
        return 0;
    }
    for (int32_t i = 0; i < count; i++) {
        int32_t uidx = sw_find_uniform(&info, ptrs[i]);
        out_indices.data[i] = (uidx >= 0) ? (uint32_t)uidx : W2_GL_INVALID_INDEX;
    }
    return 1;
}

int32_t webgl_bridge_get_active_uniforms(
    uint32_t     handle,
    uint32_t     prog_id,
    WebGlUintsRo uniform_indices,
    uint32_t     pname,
    WebGlIntsRw  out_params
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !webgl_internal_uints_ro_valid(uniform_indices) ||
        !webgl_internal_ints_rw_valid(out_params) || out_params.len < uniform_indices.len) {
        return 0;
    }
    if (uniform_indices.len == 0) {
        return 1;
    }
    if (uniform_indices.len > 65536) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetActiveUniformsiv) {
            return 0;
        }
        WebGlInt num_u = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_ACTIVE_UNIFORMS, &num_u);
        for (int64_t i = 0; i < uniform_indices.len; i++) {
            if (num_u <= 0 || uniform_indices.data[i] >= (uint32_t)num_u) {
                return 0;
            }
        }
        c->gl.glGetActiveUniformsiv(
            prog_id,
            (WebGlSizei)uniform_indices.len,
            uniform_indices.data,
            pname,
            out_params.data
        );
        return 1;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info)) {
        return 0;
    }
    for (int64_t i = 0; i < uniform_indices.len; i++) {
        if (uniform_indices.data[i] >= info.uniform_count) {
            return 0;
        }
    }
    for (int64_t i = 0; i < uniform_indices.len; i++) {
        const SwParsedUniform *u = &info.uniforms[uniform_indices.data[i]];
        if (pname == W2_GL_UNIFORM_TYPE) {
            out_params.data[i] = (int32_t)u->gl_type;
        } else if (pname == W2_GL_UNIFORM_SIZE) {
            out_params.data[i] = u->array_size;
        } else if (pname == W2_GL_UNIFORM_BLOCK_INDEX) {
            out_params.data[i] = u->block_index;
        } else if (pname == W2_GL_UNIFORM_OFFSET) {
            out_params.data[i] = u->offset;
        } else if (pname == W2_GL_UNIFORM_ARRAY_STRIDE) {
            out_params.data[i] = u->array_stride;
        } else if (pname == W2_GL_UNIFORM_MATRIX_STRIDE) {
            out_params.data[i] = u->matrix_stride;
        } else if (pname == W2_GL_UNIFORM_IS_ROW_MAJOR) {
            out_params.data[i] = 0;
        } else {
            return 0;
        }
    }
    return 1;
}

uint32_t webgl_bridge_get_uniform_block_index(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 ||
        !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return W2_GL_INVALID_INDEX;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetUniformBlockIndex) {
            return W2_GL_INVALID_INDEX;
        }
        return c->gl.glGetUniformBlockIndex(prog_id, name_buf);
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info)) {
        return W2_GL_INVALID_INDEX;
    }
    for (uint32_t i = 0; i < info.block_count; i++) {
        if (strcmp(info.blocks[i].name, name_buf) == 0) {
            return i;
        }
    }
    return W2_GL_INVALID_INDEX;
}

int32_t webgl_bridge_get_active_uniform_block_parameter(
    uint32_t handle,
    uint32_t prog_id,
    uint32_t block_index,
    uint32_t pname,
    int32_t *out_value
) {
    if (out_value) {
        *out_value = 0;
    }
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !out_value) {
        return 0;
    }
    if (pname == W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetActiveUniformBlockiv) {
            return 0;
        }
        WebGlInt num_b = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_ACTIVE_UNIFORM_BLOCKS, &num_b);
        if (num_b <= 0 || block_index >= (uint32_t)num_b) {
            return 0;
        }
        WebGlInt val = 0;
        c->gl.glGetActiveUniformBlockiv(prog_id, block_index, pname, &val);
        *out_value = val;
        return 1;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info) || block_index >= info.block_count) {
        return 0;
    }
    const SwParsedBlock *b = &info.blocks[block_index];
    if (pname == W2_GL_UNIFORM_BLOCK_BINDING) {
        *out_value = (int32_t)sw_get_ubo_binding(handle, prog_id, block_index);
        return 1;
    }
    if (pname == W2_GL_UNIFORM_BLOCK_DATA_SIZE) {
        *out_value = b->data_size;
        return 1;
    }
    if (pname == W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS) {
        *out_value = (int32_t)b->uniform_count;
        return 1;
    }
    if (pname == W2_GL_UNIFORM_BLOCK_REF_BY_VS) {
        *out_value = b->ref_vs;
        return 1;
    }
    if (pname == W2_GL_UNIFORM_BLOCK_REF_BY_FS) {
        *out_value = b->ref_fs;
        return 1;
    }
    return 0;
}

int32_t webgl_bridge_get_active_uniform_block_indices(
    uint32_t     handle,
    uint32_t     prog_id,
    uint32_t     block_index,
    WebGlUintsRw out_indices
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !webgl_internal_uints_rw_valid(out_indices)) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetActiveUniformBlockiv) {
            return -1;
        }
        WebGlInt num_b = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_ACTIVE_UNIFORM_BLOCKS, &num_b);
        if (num_b <= 0 || block_index >= (uint32_t)num_b) {
            return -1;
        }
        WebGlInt cnt = 0;
        c->gl.glGetActiveUniformBlockiv(prog_id, block_index, W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS, &cnt);
        if (cnt <= 0) {
            return 0;
        }
        WebGlInt tmp[W2_SW_MAX_UNIFORMS];
        if ((uint32_t)cnt > W2_SW_MAX_UNIFORMS) {
            WebGlInt *heap = (WebGlInt *)calloc((size_t)cnt, sizeof(WebGlInt));
            if (!heap) {
                return -1;
            }
            c->gl.glGetActiveUniformBlockiv(
                prog_id, block_index, W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES, heap
            );
            int32_t copy_n = ((int64_t)cnt > out_indices.len) ? (int32_t)out_indices.len : cnt;
            for (int32_t i = 0; i < copy_n; i++) {
                out_indices.data[i] = (uint32_t)heap[i];
            }
            free(heap);
            return copy_n;
        }
        c->gl.glGetActiveUniformBlockiv(
            prog_id, block_index, W2_GL_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES, tmp
        );
        int32_t copy_n = ((int64_t)cnt > out_indices.len) ? (int32_t)out_indices.len : cnt;
        for (int32_t i = 0; i < copy_n; i++) {
            out_indices.data[i] = (uint32_t)tmp[i];
        }
        return copy_n;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info) || block_index >= info.block_count) {
        return -1;
    }
    const SwParsedBlock *b = &info.blocks[block_index];
    int32_t copy_n = ((int64_t)b->uniform_count > out_indices.len)
        ? (int32_t)out_indices.len
        : (int32_t)b->uniform_count;
    for (int32_t i = 0; i < copy_n; i++) {
        out_indices.data[i] = b->uniform_indices[i];
    }
    return copy_n;
}

int32_t webgl_bridge_get_active_uniform_block_name(
    uint32_t     handle,
    uint32_t     prog_id,
    uint32_t     block_index,
    WebGlBytesRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !webgl_internal_bytes_rw_valid(dst)) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetActiveUniformBlockName) {
            return -1;
        }
        WebGlInt num_b = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_ACTIVE_UNIFORM_BLOCKS, &num_b);
        if (num_b <= 0 || block_index >= (uint32_t)num_b) {
            return -1;
        }
        if (dst.len == 0) {
            return 0;
        }
        WebGlSizei cap = dst.len > 65536 ? 65536 : (WebGlSizei)dst.len;
        WebGlSizei out_len = 0;
        c->gl.glGetActiveUniformBlockName(prog_id, block_index, cap, &out_len, (char *)dst.data);
        if (out_len < 0) {
            return 0;
        }
        return out_len > cap ? cap : out_len;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info) || block_index >= info.block_count) {
        return -1;
    }
    return webgl_internal_copy_str_to_slice(info.blocks[block_index].name, dst);
}

int32_t webgl_bridge_uniform_block_binding(
    uint32_t handle,
    uint32_t prog_id,
    uint32_t block_index,
    uint32_t block_binding
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glUniformBlockBinding) {
            return 0;
        }
        WebGlInt num_b = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_ACTIVE_UNIFORM_BLOCKS, &num_b);
        if (num_b <= 0 || block_index >= (uint32_t)num_b) {
            return 0;
        }
        c->gl.glUniformBlockBinding(prog_id, block_index, block_binding);
        return 1;
    }
    SwProgIntrospect info;
    if (!sw_introspect_program(c, prog_id, &info) || block_index >= info.block_count) {
        return 0;
    }
    sw_set_ubo_binding(handle, prog_id, block_index, block_binding);
    return 1;
}

int32_t webgl_bridge_get_frag_data_location(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 ||
        !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetFragDataLocation) {
            return -1;
        }
        return c->gl.glGetFragDataLocation(prog_id, name_buf);
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    SwShader *fs = webgl_internal_sw_find_shader(c, pr->fs_id);
    if (!fs || !fs->source) {
        return -1;
    }
    return sw_scan_frag_data_location(fs->source, fs->source_len, name_buf);
}

// ============================================================================
// 3. Instancing, Integer Attribs & Range Draw (WebGL 2.0)
// ============================================================================

void webgl_bridge_vertex_attrib_divisor(uint32_t handle, uint32_t index, uint32_t divisor) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glVertexAttribDivisorANGLE) {
        c->gl.glVertexAttribDivisorANGLE(index, divisor);
        return;
    }
    if (c->gl.glVertexAttribDivisor) {
        c->gl.glVertexAttribDivisor(index, divisor);
    }
}

void webgl_bridge_vertex_attrib_ipointer(
    uint32_t handle,
    uint32_t index,
    int32_t  size,
    uint32_t data_type,
    int32_t  stride,
    uint64_t offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glVertexAttribIPointer) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glVertexAttribIPointer(index, size, data_type, stride, ptr);
}

void webgl_bridge_draw_range_elements(
    uint32_t handle,
    uint32_t mode,
    uint32_t start,
    uint32_t end,
    int32_t  count,
    uint32_t index_type,
    uint64_t offset
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->gl.glDrawRangeElements) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glDrawRangeElements(mode, start, end, count, index_type, ptr);
}

// ============================================================================
// 4. Queries (WebGL 2.0)
// ============================================================================

uint32_t webgl_bridge_create_query(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGenQueries) {
            return 0;
        }
        WebGlUint id = 0;
        c->gl.glGenQueries(1, &id);
        return id;
    }
    uint32_t id = 0;
    if (!webgl_internal_sw_alloc_query(c, &id)) {
        return 0;
    }
    return id;
}

void webgl_bridge_delete_query(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glDeleteQueries) {
            WebGlUint qid = id;
            c->gl.glDeleteQueries(1, &qid);
        }
        return;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, id);
    if (q) {
        memset(q, 0, sizeof(*q));
    }
}

void webgl_bridge_begin_query(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glBeginQuery) {
            c->gl.glBeginQuery(target, id);
        }
        return;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, id);
    if (q) {
        q->target = target;
        q->begun = 1;
        q->available = 0;
        q->result = 0;
        q->result_u64 = 0;
    }
}

void webgl_bridge_end_query(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glEndQuery) {
            c->gl.glEndQuery(target);
        }
        return;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, id);
    if (q) {
        q->begun = 0;
        q->available = 1;
        if (target == WEBGL_GL_TIME_ELAPSED_EXT) {
            q->result = 1000u;
            q->result_u64 = 1000u;
        }
    }
}

uint32_t webgl_bridge_get_query_counter_bits(uint32_t handle, uint32_t target) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0u;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetQueryiv) {
            return 0u;
        }
        WebGlInt bits = 0;
        c->gl.glGetQueryiv(target, WEBGL_GL_QUERY_COUNTER_BITS_EXT, &bits);
        return bits > 0 ? (uint32_t)bits : 0u;
    }
    if (target == WEBGL_GL_TIME_ELAPSED_EXT || target == WEBGL_GL_TIMESTAMP_EXT) {
        return 64u;
    }
    return 0u;
}

uint32_t webgl_bridge_get_query_parameter(uint32_t handle, uint32_t id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetQueryObjectuiv) {
            return 0;
        }
        WebGlUint val = 0;
        c->gl.glGetQueryObjectuiv(id, pname, &val);
        return val;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, id);
    if (!q) {
        return 0;
    }
    if (pname == W2_GL_QUERY_RESULT_AVAILABLE) {
        return q->available ? 1u : 0u;
    }
    if (pname == W2_GL_QUERY_RESULT) {
        if (q->target == WEBGL_GL_TIME_ELAPSED_EXT || q->target == WEBGL_GL_TIMESTAMP_EXT) {
            return q->result_u64 != 0u ? (uint32_t)(q->result_u64 & 0xFFFFFFFFu) : q->result;
        }
        return q->result;
    }
    return 0;
}

// ============================================================================
// 5. Fence Sync (WebGL 2.0)
// ============================================================================

uint32_t webgl_bridge_fence_sync(uint32_t handle, uint32_t condition, uint32_t flags) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    uint32_t id = 0;
    SwSync *s = webgl_internal_sw_alloc_sync(c, &id);
    if (!s) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glFenceSync) {
            memset(s, 0, sizeof(*s));
            return 0;
        }
        WebGlSync ns = c->gl.glFenceSync(condition, flags);
        if (!ns) {
            memset(s, 0, sizeof(*s));
            return 0;
        }
        s->native_sync = ns;
        s->condition = condition;
        s->flags = flags;
        s->status = WEBGL_GL_UNSIGNALED;
        return id;
    }
    s->native_sync = NULL;
    s->condition = condition;
    s->flags = flags;
    s->status = WEBGL_GL_SIGNALED;
    return id;
}

void webgl_bridge_delete_sync(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    SwSync *s = webgl_internal_sw_find_sync(c, id);
    if (!s) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c) && s->native_sync && c->gl.glDeleteSync) {
        c->gl.glDeleteSync(s->native_sync);
    }
    memset(s, 0, sizeof(*s));
}

uint32_t webgl_bridge_client_wait_sync(uint32_t handle, uint32_t id, uint32_t flags, uint64_t timeout) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return W2_GL_WAIT_FAILED;
    }
    SwSync *s = webgl_internal_sw_find_sync(c, id);
    if (!s) {
        return W2_GL_WAIT_FAILED;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!s->native_sync || !c->gl.glClientWaitSync) {
            return W2_GL_WAIT_FAILED;
        }
        WebGlEnum r = c->gl.glClientWaitSync(s->native_sync, flags, timeout);
        if (r == WEBGL_GL_ALREADY_SIGNALED || r == WEBGL_GL_CONDITION_SATISFIED) {
            s->status = WEBGL_GL_SIGNALED;
        }
        return r;
    }
    s->status = WEBGL_GL_SIGNALED;
    return WEBGL_GL_ALREADY_SIGNALED;
}

void webgl_bridge_wait_sync(uint32_t handle, uint32_t id, uint32_t flags, uint64_t timeout) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    SwSync *s = webgl_internal_sw_find_sync(c, id);
    if (!s) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (s->native_sync && c->gl.glWaitSync) {
            c->gl.glWaitSync(s->native_sync, flags, timeout);
        }
        return;
    }
    s->status = WEBGL_GL_SIGNALED;
}

uint32_t webgl_bridge_get_sync_parameter(uint32_t handle, uint32_t id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    SwSync *s = webgl_internal_sw_find_sync(c, id);
    if (!s) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!s->native_sync || !c->gl.glGetSynciv) {
            return 0;
        }
        WebGlSizei out_len = 0;
        WebGlInt val = 0;
        c->gl.glGetSynciv(s->native_sync, pname, 1, &out_len, &val);
        if (pname == W2_GL_SYNC_STATUS && out_len > 0) {
            s->status = (uint32_t)val;
        }
        return out_len > 0 ? (uint32_t)val : 0u;
    }
    if (pname == W2_GL_OBJECT_TYPE) {
        return W2_GL_SYNC_FENCE;
    }
    if (pname == W2_GL_SYNC_STATUS) {
        return s->status;
    }
    if (pname == W2_GL_SYNC_CONDITION) {
        return s->condition;
    }
    if (pname == W2_GL_SYNC_FLAGS) {
        return s->flags;
    }
    return 0;
}

// ============================================================================
// 6. Transform Feedback (WebGL 2.0)
// ============================================================================

uint32_t webgl_bridge_create_transform_feedback(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGenTransformFeedbacks) {
            return 0;
        }
        WebGlUint id = 0;
        c->gl.glGenTransformFeedbacks(1, &id);
        return id;
    }
    uint32_t id = 0;
    if (!webgl_internal_sw_alloc_tfb(c, &id)) {
        return 0;
    }
    return id;
}

void webgl_bridge_delete_transform_feedback(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_tfb == id) {
        c->bound_tfb = 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glDeleteTransformFeedbacks) {
            WebGlUint tid = id;
            c->gl.glDeleteTransformFeedbacks(1, &tid);
        }
        return;
    }
    SwTfb *tf = webgl_internal_sw_find_tfb(c, id);
    if (tf) {
        memset(tf, 0, sizeof(*tf));
    }
}

void webgl_bridge_bind_transform_feedback(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->bound_tfb = id;
    if (webgl_internal_is_angle_ctx(c) && c->gl.glBindTransformFeedback) {
        c->gl.glBindTransformFeedback(target, id);
    }
}

void webgl_bridge_begin_transform_feedback(uint32_t handle, uint32_t primitive_mode) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glBeginTransformFeedback) {
            c->gl.glBeginTransformFeedback(primitive_mode);
        }
        return;
    }
    SwTfb *tf = webgl_internal_sw_find_tfb(c, c->bound_tfb);
    if (tf) {
        tf->tf_active = 1;
        tf->paused = 0;
        tf->mode = primitive_mode;
    }
}

void webgl_bridge_end_transform_feedback(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glEndTransformFeedback) {
            c->gl.glEndTransformFeedback();
        }
        return;
    }
    SwTfb *tf = webgl_internal_sw_find_tfb(c, c->bound_tfb);
    if (tf) {
        tf->tf_active = 0;
        tf->paused = 0;
        tf->mode = 0;
    }
}

void webgl_bridge_pause_transform_feedback(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glPauseTransformFeedback) {
            c->gl.glPauseTransformFeedback();
        }
        return;
    }
    SwTfb *tf = webgl_internal_sw_find_tfb(c, c->bound_tfb);
    if (tf) {
        tf->paused = 1;
    }
}

void webgl_bridge_resume_transform_feedback(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glResumeTransformFeedback) {
            c->gl.glResumeTransformFeedback();
        }
        return;
    }
    SwTfb *tf = webgl_internal_sw_find_tfb(c, c->bound_tfb);
    if (tf) {
        tf->paused = 0;
    }
}

int32_t webgl_bridge_transform_feedback_varyings(
    uint32_t     handle,
    uint32_t     prog_id,
    int32_t      count,
    WebGlBytesRo packed_names,
    uint32_t     buffer_mode
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || count < 0 || (uint32_t)count > WEBGL_MAX_TF_VARYINGS) {
        return 0;
    }
    const char *ptrs[WEBGL_MAX_TF_VARYINGS];
    if (count > 0 && !unpack_nul_names(packed_names, count, ptrs, (int32_t)WEBGL_MAX_TF_VARYINGS)) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glTransformFeedbackVaryings) {
            return 0;
        }
        c->gl.glTransformFeedbackVaryings(prog_id, count, count > 0 ? ptrs : NULL, buffer_mode);
        return 1;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    pr->tf_mode = buffer_mode;
    pr->tf_varying_count = (uint32_t)count;
    for (int32_t i = 0; i < count; i++) {
        w2_copy_cstr(pr->tf_varyings[i], sizeof(pr->tf_varyings[i]), ptrs[i]);
    }
    return 1;
}

int32_t webgl_bridge_program_tf_varying_count(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt cnt = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_TRANSFORM_FEEDBACK_VARYINGS, &cnt);
        return cnt > 0 ? (int32_t)cnt : 0;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return 0;
    }
    return (int32_t)pr->tf_varying_count;
}

int32_t webgl_bridge_get_transform_feedback_varying(
    uint32_t     handle,
    uint32_t     prog_id,
    uint32_t     index,
    int32_t     *out_size,
    uint32_t    *out_type,
    WebGlBytesRw dst_name
) {
    if (out_size) { *out_size = 0; }
    if (out_type) { *out_type = 0; }
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !out_size || !out_type || !webgl_internal_bytes_rw_valid(dst_name)) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetTransformFeedbackVarying) {
            return -1;
        }
        WebGlInt num_v = 0;
        c->gl.glGetProgramiv(prog_id, W2_GL_TRANSFORM_FEEDBACK_VARYINGS, &num_v);
        if (num_v <= 0 || index >= (uint32_t)num_v) {
            return -1;
        }
        if (dst_name.len == 0) {
            return 0;
        }
        WebGlSizei cap = dst_name.len > 65536 ? 65536 : (WebGlSizei)dst_name.len;
        WebGlSizei out_len = 0;
        WebGlSizei sz = 0;
        WebGlEnum tp = 0;
        c->gl.glGetTransformFeedbackVarying(
            prog_id,
            index,
            cap,
            &out_len,
            &sz,
            &tp,
            (char *)dst_name.data
        );
        *out_size = sz;
        *out_type = tp;
        if (out_len < 0) {
            return 0;
        }
        return out_len > cap ? cap : out_len;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok || index >= pr->tf_varying_count) {
        return -1;
    }
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    sw_infer_vs_varying(
        vs ? vs->source : NULL,
        vs ? vs->source_len : 0u,
        pr->tf_varyings[index],
        out_size,
        out_type
    );
    return webgl_internal_copy_str_to_slice(pr->tf_varyings[index], dst_name);
}
