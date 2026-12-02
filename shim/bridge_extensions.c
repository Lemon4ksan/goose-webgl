// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/bridge_extensions.c - C11 bridge for browser-grade WebGL extensions:
// ANGLE requestable-extension probing & activation, WEBGL_multi_draw,
// and EXT_disjoint_timer_query_webgl2 (timestamp counters & 64-bit queries).

#include "angle_bridge_internal.h"

#define EXT_GL_REQUESTABLE_EXTENSIONS_ANGLE     0x93A8u
#define EXT_GL_NUM_REQUESTABLE_EXTENSIONS_ANGLE 0x93A9u

typedef struct {
    const char *webgl_name;
    const char *gl_name;
    const char *alt_gl_name;
    int         always_supported;
    uint32_t    ver_mask; // 1 = WebGL 1 only, 2 = WebGL 2 only, 3 = both
} WebGlExtMapEntry;

static const WebGlExtMapEntry kWebGlExtMap[] = {
    {"WEBGL_lose_context",              NULL,                                  NULL,                                     1, 3u},
    {"WEBGL_debug_renderer_info",       NULL,                                  NULL,                                     1, 3u},
    {"WEBGL_multi_draw",                "GL_ANGLE_multi_draw",                 NULL,                                     1, 3u},
    {"EXT_texture_filter_anisotropic",  "GL_EXT_texture_filter_anisotropic",   NULL,                                     0, 3u},
    {"KHR_parallel_shader_compile",     "GL_KHR_parallel_shader_compile",      NULL,                                     0, 3u},
    {"EXT_disjoint_timer_query_webgl2", "GL_EXT_disjoint_timer_query",         NULL,                                     0, 2u},
    {"EXT_color_buffer_float",          "GL_EXT_color_buffer_float",           NULL,                                     0, 2u},
    {"EXT_color_buffer_half_float",     "GL_EXT_color_buffer_half_float",      NULL,                                     0, 3u},
    {"OES_texture_float_linear",        "GL_OES_texture_float_linear",         NULL,                                     0, 3u},
    {"EXT_float_blend",                 "GL_EXT_float_blend",                  NULL,                                     0, 3u},
    {"OES_element_index_uint",          "GL_OES_element_index_uint",           NULL,                                     0, 1u},
    {"OES_standard_derivatives",        "GL_OES_standard_derivatives",         NULL,                                     0, 1u},
    {"OES_vertex_array_object",         "GL_OES_vertex_array_object",          NULL,                                     0, 1u},
    {"ANGLE_instanced_arrays",          "GL_ANGLE_instanced_arrays",           NULL,                                     0, 1u},
    {"OES_texture_half_float",          "GL_OES_texture_half_float",           NULL,                                     0, 1u},
    {"OES_texture_float",               "GL_OES_texture_float",                NULL,                                     0, 1u},
    {"WEBGL_color_buffer_float",        "GL_CHROMIUM_color_buffer_float_rgba", "GL_EXT_color_buffer_float",              0, 1u},
};

static void ext_drain_gl_errors(const BridgeCtx *c) {
    if (!c || !c->gl.glGetError) {
        return;
    }
    for (int i = 0; i < 8; i++) {
        if (c->gl.glGetError() == WEBGL_GL_NO_ERROR) {
            break;
        }
    }
}

static int ext_token_in_str(const char *haystack, const char *needle) {
    if (!haystack || !needle || needle[0] == '\0') {
        return 0;
    }
    size_t nlen = strlen(needle);
    const char *p = haystack;
    while (*p != '\0') {
        while (*p == ' ') {
            p++;
        }
        const char *start = p;
        while (*p != '\0' && *p != ' ') {
            p++;
        }
        size_t tlen = (size_t)(p - start);
        if (tlen == nlen && memcmp(start, needle, nlen) == 0) {
            return 1;
        }
    }
    return 0;
}

static int ext_in_gl_list(const BridgeCtx *c, WebGlEnum list_enum, WebGlEnum count_enum, const char *needle) {
    if (!c || !needle || needle[0] == '\0') {
        return 0;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3 && c->gl.glGetStringi) {
        WebGlInt count = 0;
        c->gl.glGetIntegerv(count_enum, &count);
        if (count > 0) {
            for (WebGlInt i = 0; i < count; i++) {
                const uint8_t *ext = c->gl.glGetStringi(list_enum, (WebGlUint)i);
                if (ext && strcmp((const char *)ext, needle) == 0) {
                    return 1;
                }
            }
            return 0;
        }
        // Clear any error if count_enum (e.g. requestable extensions) is unsupported.
        if (count_enum != WEBGL_GL_NUM_EXTENSIONS) {
            ext_drain_gl_errors(c);
        }
    }
    const uint8_t *s = c->gl.glGetString(list_enum);
    if (!s) {
        if (list_enum != WEBGL_GL_EXTENSIONS) {
            ext_drain_gl_errors(c);
        }
        return 0;
    }
    return ext_token_in_str((const char *)s, needle);
}

static const WebGlExtMapEntry *ext_find_map(const char *name) {
    size_t n = sizeof(kWebGlExtMap) / sizeof(kWebGlExtMap[0]);
    for (size_t i = 0; i < n; i++) {
        if (strcmp(kWebGlExtMap[i].webgl_name, name) == 0) {
            return &kWebGlExtMap[i];
        }
    }
    return NULL;
}

static int ext_check_angle_gl_name(const BridgeCtx *c, const char *gl_name, int *out_needs_request) {
    if (out_needs_request) {
        *out_needs_request = 0;
    }
    if (!gl_name || gl_name[0] == '\0') {
        return 0;
    }
    if (ext_in_gl_list(c, WEBGL_GL_EXTENSIONS, WEBGL_GL_NUM_EXTENSIONS, gl_name)) {
        return 1;
    }
    if (ext_in_gl_list(c, EXT_GL_REQUESTABLE_EXTENSIONS_ANGLE, EXT_GL_NUM_REQUESTABLE_EXTENSIONS_ANGLE, gl_name)) {
        if (out_needs_request) {
            *out_needs_request = 1;
        }
        return 1;
    }
    return 0;
}

static int ext_is_supported_cstr(const BridgeCtx *c, const char *name, const char **out_gl_name, int *out_needs_request) {
    if (out_gl_name) {
        *out_gl_name = NULL;
    }
    if (out_needs_request) {
        *out_needs_request = 0;
    }
    if (!c || !name || name[0] == '\0') {
        return 0;
    }
    const WebGlExtMapEntry *m = ext_find_map(name);
    if (!m) {
        return 0;
    }
    uint32_t ver_bit = (c->webgl_version == 1u) ? 1u : 2u;
    if ((m->ver_mask & ver_bit) == 0u) {
        return 0;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return 1;
    }
    if (m->gl_name) {
        int req = 0;
        if (ext_check_angle_gl_name(c, m->gl_name, &req)) {
            if (out_gl_name) { *out_gl_name = m->gl_name; }
            if (out_needs_request) { *out_needs_request = req; }
            return 1;
        }
    }
    if (m->alt_gl_name) {
        int req = 0;
        if (ext_check_angle_gl_name(c, m->alt_gl_name, &req)) {
            if (out_gl_name) { *out_gl_name = m->alt_gl_name; }
            if (out_needs_request) { *out_needs_request = req; }
            return 1;
        }
    }
    return m->always_supported ? 1 : 0;
}

int32_t webgl_bridge_extensions_ready(void) {
    return 1;
}

int32_t is_extension_supported_native(uint32_t handle, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[256];
    if (!c || name.len <= 0 || !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return 0;
    }
    return ext_is_supported_cstr(c, name_buf, NULL, NULL) ? 1 : 0;
}

static void ext_try_request_angle_name(const BridgeCtx *c, const char *gl_name) {
    if (!c || !gl_name || !c->gl.glRequestExtensionANGLE) {
        return;
    }
    int req = 0;
    if (ext_check_angle_gl_name(c, gl_name, &req) && req) {
        c->gl.glRequestExtensionANGLE(gl_name);
        ext_drain_gl_errors(c);
    }
}

int32_t request_extension_native(uint32_t handle, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[256];
    if (!c || name.len <= 0 || !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return 0;
    }
    const WebGlExtMapEntry *m = ext_find_map(name_buf);
    if (!m || !ext_is_supported_cstr(c, name_buf, NULL, NULL)) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glRequestExtensionANGLE) {
        if (strcmp(name_buf, "WEBGL_color_buffer_float") == 0) {
            ext_try_request_angle_name(c, "GL_OES_texture_float");
        }
        ext_try_request_angle_name(c, m->gl_name);
        ext_try_request_angle_name(c, m->alt_gl_name);
        if (strcmp(name_buf, "WEBGL_multi_draw") == 0 && c->webgl_version == 1u) {
            ext_try_request_angle_name(c, "GL_ANGLE_instanced_arrays");
        }
        if (strcmp(name_buf, "WEBGL_color_buffer_float") == 0 ||
            strcmp(name_buf, "EXT_color_buffer_float") == 0) {
            ext_try_request_angle_name(c, "GL_EXT_float_blend");
        }
    }
    return 1;
}

// ============================================================================
// WEBGL_multi_draw C11 bridge
// ============================================================================

typedef struct {
    const uint64_t *data;
    int64_t         len;
} WebGlU64sRo;

static int ext_u64s_ro_valid(WebGlU64sRo s) {
    return s.len >= 0 && (s.len == 0 || s.data != NULL);
}

static int angle_has_multi_draw_active(const BridgeCtx *c) {
    return ext_in_gl_list(c, WEBGL_GL_EXTENSIONS, WEBGL_GL_NUM_EXTENSIONS, "GL_ANGLE_multi_draw");
}

void webgl_bridge_multi_draw_arrays(
    uint32_t    handle,
    uint32_t    mode,
    WebGlIntsRo firsts,
    WebGlIntsRo counts,
    int32_t     drawcount
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || drawcount <= 0 || !webgl_internal_ints_ro_valid(firsts) || !webgl_internal_ints_ro_valid(counts)) {
        return;
    }
    if (firsts.len < (int64_t)drawcount || counts.len < (int64_t)drawcount) {
        return;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->gl.glMultiDrawArraysANGLE && angle_has_multi_draw_active(c)) {
        c->gl.glMultiDrawArraysANGLE(mode, firsts.data, counts.data, drawcount);
        return;
    }
    for (int32_t i = 0; i < drawcount; i++) {
        if (counts.data[i] > 0) {
            c->gl.glDrawArrays(mode, firsts.data[i], counts.data[i]);
        }
    }
}

void webgl_bridge_multi_draw_elements(
    uint32_t    handle,
    uint32_t    mode,
    WebGlIntsRo counts,
    uint32_t    index_type,
    WebGlU64sRo offsets,
    int32_t     drawcount
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || drawcount <= 0 || !webgl_internal_ints_ro_valid(counts) || !ext_u64s_ro_valid(offsets)) {
        return;
    }
    if (counts.len < (int64_t)drawcount || offsets.len < (int64_t)drawcount) {
        return;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->gl.glMultiDrawElementsANGLE && angle_has_multi_draw_active(c)) {
        const void *stack_ptrs[64];
        const void **ptrs = stack_ptrs;
        int heap_alloc = 0;
        if (drawcount > 64) {
            ptrs = (const void **)malloc((size_t)drawcount * sizeof(const void *));
            if (!ptrs) {
                return;
            }
            heap_alloc = 1;
        }
        for (int32_t i = 0; i < drawcount; i++) {
            ptrs[i] = (const void *)(uintptr_t)offsets.data[i];
        }
        c->gl.glMultiDrawElementsANGLE(mode, counts.data, index_type, ptrs, drawcount);
        if (heap_alloc) {
            free((void *)ptrs);
        }
        return;
    }
    for (int32_t i = 0; i < drawcount; i++) {
        if (counts.data[i] > 0) {
            c->gl.glDrawElements(mode, counts.data[i], index_type, (const void *)(uintptr_t)offsets.data[i]);
        }
    }
}

void webgl_bridge_multi_draw_arrays_instanced(
    uint32_t    handle,
    uint32_t    mode,
    WebGlIntsRo firsts,
    WebGlIntsRo counts,
    WebGlIntsRo instance_counts,
    int32_t     drawcount
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || drawcount <= 0 || !webgl_internal_ints_ro_valid(firsts) ||
        !webgl_internal_ints_ro_valid(counts) || !webgl_internal_ints_ro_valid(instance_counts)) {
        return;
    }
    if (firsts.len < (int64_t)drawcount || counts.len < (int64_t)drawcount ||
        instance_counts.len < (int64_t)drawcount) {
        return;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->gl.glMultiDrawArraysInstancedANGLE && angle_has_multi_draw_active(c)) {
        c->gl.glMultiDrawArraysInstancedANGLE(mode, firsts.data, counts.data, instance_counts.data, drawcount);
        return;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glDrawArraysInstancedANGLE) {
        for (int32_t i = 0; i < drawcount; i++) {
            if (counts.data[i] > 0 && instance_counts.data[i] > 0) {
                c->gl.glDrawArraysInstancedANGLE(mode, firsts.data[i], counts.data[i], instance_counts.data[i]);
            }
        }
        return;
    }
    if (!c->gl.glDrawArraysInstanced) {
        return;
    }
    for (int32_t i = 0; i < drawcount; i++) {
        if (counts.data[i] > 0 && instance_counts.data[i] > 0) {
            c->gl.glDrawArraysInstanced(mode, firsts.data[i], counts.data[i], instance_counts.data[i]);
        }
    }
}

void webgl_bridge_multi_draw_elements_instanced(
    uint32_t    handle,
    uint32_t    mode,
    WebGlIntsRo counts,
    uint32_t    index_type,
    WebGlU64sRo offsets,
    WebGlIntsRo instance_counts,
    int32_t     drawcount
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || drawcount <= 0 || !webgl_internal_ints_ro_valid(counts) ||
        !webgl_internal_ints_ro_valid(instance_counts) || !ext_u64s_ro_valid(offsets)) {
        return;
    }
    if (counts.len < (int64_t)drawcount || offsets.len < (int64_t)drawcount ||
        instance_counts.len < (int64_t)drawcount) {
        return;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->gl.glMultiDrawElementsInstancedANGLE && angle_has_multi_draw_active(c)) {
        const void *stack_ptrs[64];
        const void **ptrs = stack_ptrs;
        int heap_alloc = 0;
        if (drawcount > 64) {
            ptrs = (const void **)malloc((size_t)drawcount * sizeof(const void *));
            if (!ptrs) {
                return;
            }
            heap_alloc = 1;
        }
        for (int32_t i = 0; i < drawcount; i++) {
            ptrs[i] = (const void *)(uintptr_t)offsets.data[i];
        }
        c->gl.glMultiDrawElementsInstancedANGLE(
            mode, counts.data, index_type, ptrs, instance_counts.data, drawcount
        );
        if (heap_alloc) {
            free((void *)ptrs);
        }
        return;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glDrawElementsInstancedANGLE) {
        for (int32_t i = 0; i < drawcount; i++) {
            if (counts.data[i] > 0 && instance_counts.data[i] > 0) {
                c->gl.glDrawElementsInstancedANGLE(
                    mode, counts.data[i], index_type,
                    (const void *)(uintptr_t)offsets.data[i],
                    instance_counts.data[i]
                );
            }
        }
        return;
    }
    if (!c->gl.glDrawElementsInstanced) {
        return;
    }
    for (int32_t i = 0; i < drawcount; i++) {
        if (counts.data[i] > 0 && instance_counts.data[i] > 0) {
            c->gl.glDrawElementsInstanced(
                mode, counts.data[i], index_type,
                (const void *)(uintptr_t)offsets.data[i],
                instance_counts.data[i]
            );
        }
    }
}

// ============================================================================
// EXT_disjoint_timer_query_webgl2 C11 bridge
// ============================================================================

void webgl_bridge_query_counter_ext(uint32_t handle, uint32_t query_id, uint32_t target) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || query_id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glQueryCounterEXT) {
            c->gl.glQueryCounterEXT(query_id, target);
        }
        return;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, query_id);
    if (q) {
        q->target = target;
        q->begun = 0;
        q->available = 1;
        q->result = 1000u;
        q->result_u64 = 1000000ull;
    }
}

uint64_t webgl_bridge_get_query_parameter_u64(uint32_t handle, uint32_t query_id, uint32_t pname) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || query_id == 0) {
        return 0ull;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (pname == 0x8867u /* GL_QUERY_RESULT_AVAILABLE */ && c->gl.glGetQueryObjectuiv) {
            WebGlUint avail = 0u;
            c->gl.glGetQueryObjectuiv(query_id, pname, &avail);
            return (uint64_t)avail;
        }
        if (c->gl.glGetQueryObjectui64vEXT) {
            WebGlUint64 val = 0ull;
            c->gl.glGetQueryObjectui64vEXT(query_id, pname, &val);
            return val;
        }
        if (c->gl.glGetQueryObjectuiv) {
            WebGlUint val32 = 0u;
            c->gl.glGetQueryObjectuiv(query_id, pname, &val32);
            return (uint64_t)val32;
        }
        return 0ull;
    }
    SwQuery *q = webgl_internal_sw_find_query(c, query_id);
    if (!q) {
        return 0ull;
    }
    if (pname == 0x8867u /* GL_QUERY_RESULT_AVAILABLE */) {
        return q->available ? 1ull : 0ull;
    }
    return q->result_u64 != 0ull ? q->result_u64 : (uint64_t)q->result;
}

int32_t webgl_bridge_get_query_counter_bits_ext(uint32_t handle, uint32_t target) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (!c->gl.glGetQueryiv) {
            return 0;
        }
        WebGlInt bits = 0;
        c->gl.glGetQueryiv(target, WEBGL_GL_QUERY_COUNTER_BITS_EXT, &bits);
        return bits;
    }
    if (target == WEBGL_GL_TIME_ELAPSED_EXT || target == WEBGL_GL_TIMESTAMP_EXT) {
        return 64;
    }
    return 0;
}
