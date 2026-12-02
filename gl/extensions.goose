// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 1.0/2.0 browser-grade extension APIs:
// - WEBGL_lose_context (`lose_context`, `restore_context`)
// - WEBGL_multi_draw (`multi_draw_*_webgl`)
// - EXT_disjoint_timer_query_webgl2 (`query_counter_ext`, `get_query_parameter_u64`,
//   `get_query_counter_bits_ext`)
namespace webgl;

import .constants;
import .state;
import .context;

// ---- C11 bridge extern declarations (shim/bridge_extensions.c) -------------

extern fn native_extensions_ready() -> i32 = "webgl_bridge_extensions_ready";
extern fn is_extension_supported_native(
    handle: u32,
    name:   const u8[:],
) -> i32 = "is_extension_supported_native";
extern fn request_extension_native(
    handle: u32,
    name:   const u8[:],
) -> i32 = "request_extension_native";

extern fn native_multi_draw_arrays(
    handle:    u32,
    mode:      u32,
    firsts:    const i32[:],
    counts:    const i32[:],
    drawcount: i32,
) = "webgl_bridge_multi_draw_arrays";
extern fn native_multi_draw_elements(
    handle:     u32,
    mode:       u32,
    counts:     const i32[:],
    index_type: u32,
    offsets:    const u64[:],
    drawcount:  i32,
) = "webgl_bridge_multi_draw_elements";
extern fn native_multi_draw_arrays_instanced(
    handle:          u32,
    mode:            u32,
    firsts:          const i32[:],
    counts:          const i32[:],
    instance_counts: const i32[:],
    drawcount:       i32,
) = "webgl_bridge_multi_draw_arrays_instanced";
extern fn native_multi_draw_elements_instanced(
    handle:          u32,
    mode:            u32,
    counts:          const i32[:],
    index_type:      u32,
    offsets:         const u64[:],
    instance_counts: const i32[:],
    drawcount:       i32,
) = "webgl_bridge_multi_draw_elements_instanced";

extern fn native_query_counter_ext(
    handle:   u32,
    query_id: u32,
    target:   u32,
) = "webgl_bridge_query_counter_ext";
extern fn native_get_query_parameter_u64(
    handle:   u32,
    query_id: u32,
    pname:    u32,
) -> u64 = "webgl_bridge_get_query_parameter_u64";
extern fn native_get_query_counter_bits_ext(
    handle: u32,
    target: u32,
) -> i32 = "webgl_bridge_get_query_counter_bits_ext";

fn webgl_extensions_ready() -> bool {
    return native_extensions_ready() != 0;
}

// ---- WEBGL_lose_context ----------------------------------------------------

fn lose_context(ctx: WebGlContext&) {
    guard ctx.initialized && !ctx.context_lost else { return; }
    guard ctx.ext_lose_context else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.context_lost = true;
    ctx.context_lost_error_pending = true;
}

fn restore_context(ctx: WebGlContext&) -> bool {
    guard ctx.initialized && ctx.context_lost && ctx.ext_lose_context else {
        return false;
    }
    let width = ctx.width;
    let height = ctx.height;
    let backend = ctx.requested_backend;
    let limits = ctx.limits;
    let attrs = ctx.attrs;
    let platform = ctx.requested_platform;
    let ver = ctx.webgl_version;
    let defer_q = ctx.defer_async_queries;
    var lib_dir: u8[>..] = [];
    if ctx.saved_lib_dir.len > 0 {
        lib_dir.append(ctx.saved_lib_dir[..]);
    }
    webgl_destroy_context(ctx);
    let ok = webgl_create_context(
        ctx,
        width,
        height,
        backend,
        limits,
        lib_dir[..],
        attrs,
        platform,
        ver,
    ) == WebGlError.Ok;
    if ok {
        ctx.defer_async_queries = defer_q;
    }
    return ok;
}

// ---- WEBGL_multi_draw ------------------------------------------------------

fn validate_multi_draw_common(ctx: WebGlContext&, mode: u32, drawcount: i32) -> bool {
    guard context_ready(ctx) else { return false; }
    guard ctx.ext_multi_draw else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    guard drawcount >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return validate_draw_feedback_loop(ctx);
}

fn multi_draw_arrays_webgl(
    ctx:       WebGlContext&,
    mode:      u32,
    firsts:    const i32[:],
    counts:    const i32[:],
    drawcount: i32,
) {
    guard validate_multi_draw_common(ctx, mode, drawcount) else { return; }
    guard firsts.len >= drawcount && counts.len >= drawcount else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 0..drawcount {
        let f = firsts[i];
        let c = counts[i];
        guard f >= 0 && c >= 0 && (c as u32) <= ctx.limits.max_draw_count else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        guard validate_draw_arrays_vbos(ctx, f, c, false, 1) else { return; }
    }
    if drawcount == 0 { return; }
    native_multi_draw_arrays(ctx.native_handle, mode, firsts, counts, drawcount);
}

fn multi_draw_elements_webgl(
    ctx:        WebGlContext&,
    mode:       u32,
    counts:     const i32[:],
    index_type: u32,
    offsets:    const u64[:],
    drawcount:  i32,
) {
    guard validate_multi_draw_common(ctx, mode, drawcount) else { return; }
    guard index_type_byte_size(index_type) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard counts.len >= drawcount && offsets.len >= drawcount else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 0..drawcount {
        let c = counts[i];
        guard c >= 0 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        guard validate_draw_elements_vbo_bounds(ctx, c, index_type, offsets[i], 1) else { return; }
        guard (c as u32) <= ctx.limits.max_draw_count else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    if drawcount == 0 { return; }
    native_multi_draw_elements(ctx.native_handle, mode, counts, index_type, offsets, drawcount);
}

fn multi_draw_arrays_instanced_webgl(
    ctx:             WebGlContext&,
    mode:            u32,
    firsts:          const i32[:],
    counts:          const i32[:],
    instance_counts: const i32[:],
    drawcount:       i32,
) {
    guard validate_multi_draw_common(ctx, mode, drawcount) else { return; }
    guard firsts.len >= drawcount && counts.len >= drawcount && instance_counts.len >= drawcount else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 0..drawcount {
        let f = firsts[i];
        let c = counts[i];
        let ic = instance_counts[i];
        guard f >= 0 && c >= 0 && ic >= 0 && (c as u32) <= ctx.limits.max_draw_count else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        guard validate_draw_arrays_vbos(ctx, f, c, true, ic) else { return; }
    }
    if drawcount == 0 { return; }
    native_multi_draw_arrays_instanced(
        ctx.native_handle,
        mode,
        firsts,
        counts,
        instance_counts,
        drawcount,
    );
}

fn multi_draw_elements_instanced_webgl(
    ctx:             WebGlContext&,
    mode:            u32,
    counts:          const i32[:],
    index_type:      u32,
    offsets:         const u64[:],
    instance_counts: const i32[:],
    drawcount:       i32,
) {
    guard validate_multi_draw_common(ctx, mode, drawcount) else { return; }
    guard index_type_byte_size(index_type) > 0 else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard counts.len >= drawcount && offsets.len >= drawcount && instance_counts.len >= drawcount else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    for i in 0..drawcount {
        let c = counts[i];
        let ic = instance_counts[i];
        guard c >= 0 && ic >= 0 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
        guard validate_draw_elements_vbo_bounds(ctx, c, index_type, offsets[i], ic) else { return; }
        guard (c as u32) <= ctx.limits.max_draw_count else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    if drawcount == 0 { return; }
    native_multi_draw_elements_instanced(
        ctx.native_handle,
        mode,
        counts,
        index_type,
        offsets,
        instance_counts,
        drawcount,
    );
}

// ---- EXT_disjoint_timer_query_webgl2 ---------------------------------------

fn query_counter_ext(ctx: WebGlContext&, query: u32, target: u32) {
    guard context_ready(ctx) else { return; }
    guard is_webgl2_context(ctx) && ctx.ext_disjoint_timer_query else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard target == GL_TIMESTAMP_EXT else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_query(ctx, query);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let q .= ctx.queries[idx];
    guard !q.active else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard q.target == 0 || q.target == GL_TIMESTAMP_EXT else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    q.ever_bound = true;
    q.target = GL_TIMESTAMP_EXT;
    q.available = true;
    q.ended_epoch = ctx.event_loop_epoch;
    q.result_u64 = 1000000;
    native_query_counter_ext(ctx.native_handle, q.native_id, target);
}

fn get_query_parameter_u64(ctx: WebGlContext&, query: u32, pname: u32) -> u64 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard is_webgl2_context(ctx) else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    guard pname == GL_QUERY_RESULT || pname == GL_QUERY_RESULT_AVAILABLE else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    let idx, ok = lookup_query(ctx, query);
    guard ok && !ctx.queries[idx].active else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    let qt = ctx.queries[idx].target;
    if !ctx.ext_disjoint_timer_query || (qt != GL_TIME_ELAPSED_EXT && qt != GL_TIMESTAMP_EXT) {
        return get_query_parameter(ctx, query, pname);
    }
    if ctx.defer_async_queries && pname == GL_QUERY_RESULT_AVAILABLE &&
        ctx.queries[idx].ended_epoch == ctx.event_loop_epoch {
        return 0;
    }
    return native_get_query_parameter_u64(ctx.native_handle, ctx.queries[idx].native_id, pname);
}

fn get_query_counter_bits_ext(ctx: WebGlContext&, target: u32) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else { ctx.last_query_ok = false; return 0; }
    guard is_webgl2_context(ctx) && ctx.ext_disjoint_timer_query else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    guard target == GL_TIME_ELAPSED_EXT || target == GL_TIMESTAMP_EXT else {
        ctx.last_query_ok = false;
        record_gl_error(ctx, GL_INVALID_ENUM);
        return 0;
    }
    return native_get_query_counter_bits_ext(ctx.native_handle, target);
}
