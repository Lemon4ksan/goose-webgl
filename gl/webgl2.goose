// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// WebGL 2.0 buffer copy/readback, indexed UBO/TFB bindings, UBO & frag-data
// introspection, instanced/integer vertex attribs, drawRangeElements, queries,
// fence sync objects, and transform feedback.
namespace webgl;

import .constants;
import .state;
import .context;

const WEBGL2_MAX_TF_VARYINGS:   i64 = 16;
const WEBGL2_MAX_TF_NAME_BYTES: i64 = 63;
const WEBGL2_PACK_BATCH_LIMIT:  i64 = 64;
const WEBGL2_MAX_NAME_BYTES:    i64 = 1023;

// ---- C11 bridge extern declarations (shim/bridge_webgl2.c) -----------------

extern fn native_copy_buffer_sub_data(
    handle:       u32,
    read_target:  u32,
    write_target: u32,
    read_offset:  u64,
    write_offset: u64,
    size:         u64,
) = "webgl_bridge_copy_buffer_sub_data";
extern fn native_get_buffer_sub_data(
    handle:          u32,
    target:          u32,
    src_byte_offset: u64,
    dst:             u8[:],
) -> i32 = "webgl_bridge_get_buffer_sub_data";
extern fn native_get_ubo_alignment(handle: u32) -> u32 = "webgl_bridge_get_ubo_alignment";
extern fn native_bind_buffer_base(
    handle: u32,
    target: u32,
    index:  u32,
    id:     u32,
) = "webgl_bridge_bind_buffer_base";
extern fn native_bind_buffer_range(
    handle: u32,
    target: u32,
    index:  u32,
    id:     u32,
    offset: u64,
    size:   u64,
) = "webgl_bridge_bind_buffer_range";

extern fn native_get_uniform_indices(
    handle:       u32,
    prog_id:      u32,
    count:        i32,
    packed_names: const u8[:],
    out_indices:  u32[:],
) -> i32 = "webgl_bridge_get_uniform_indices";
extern fn native_get_active_uniforms(
    handle:          u32,
    prog_id:         u32,
    uniform_indices: const u32[:],
    pname:           u32,
    out_params:      i32[:],
) -> i32 = "webgl_bridge_get_active_uniforms";
extern fn native_get_uniform_block_index(
    handle:  u32,
    prog_id: u32,
    name:    const u8[:],
) -> u32 = "webgl_bridge_get_uniform_block_index";
extern fn native_get_active_uniform_block_parameter(
    handle:      u32,
    prog_id:     u32,
    block_index: u32,
    pname:       u32,
    out_value:   i32&,
) -> i32 = "webgl_bridge_get_active_uniform_block_parameter";
extern fn native_get_active_uniform_block_indices(
    handle:      u32,
    prog_id:     u32,
    block_index: u32,
    out_indices: u32[:],
) -> i32 = "webgl_bridge_get_active_uniform_block_indices";
extern fn native_get_active_uniform_block_name(
    handle:      u32,
    prog_id:     u32,
    block_index: u32,
    dst:         u8[:],
) -> i32 = "webgl_bridge_get_active_uniform_block_name";
extern fn native_uniform_block_binding(
    handle:        u32,
    prog_id:       u32,
    block_index:   u32,
    block_binding: u32,
) -> i32 = "webgl_bridge_uniform_block_binding";
extern fn native_get_frag_data_location(
    handle:  u32,
    prog_id: u32,
    name:    const u8[:],
) -> i32 = "webgl_bridge_get_frag_data_location";

extern fn native_vertex_attrib_divisor(
    handle:  u32,
    index:   u32,
    divisor: u32,
) = "webgl_bridge_vertex_attrib_divisor";
extern fn native_vertex_attrib_ipointer(
    handle:    u32,
    index:     u32,
    size:      i32,
    data_type: u32,
    stride:    i32,
    offset:    u64,
) = "webgl_bridge_vertex_attrib_ipointer";
extern fn native_draw_range_elements(
    handle:     u32,
    mode:       u32,
    start:      u32,
    end:        u32,
    count:      i32,
    index_type: u32,
    offset:     u64,
) = "webgl_bridge_draw_range_elements";

extern fn native_create_query(handle: u32) -> u32 = "webgl_bridge_create_query";
extern fn native_delete_query(handle: u32, id: u32) = "webgl_bridge_delete_query";
extern fn native_begin_query(handle: u32, target: u32, id: u32) = "webgl_bridge_begin_query";
extern fn native_end_query(handle: u32, target: u32, id: u32) = "webgl_bridge_end_query";
extern fn native_get_query_counter_bits(
    handle: u32,
    target: u32,
) -> u32 = "webgl_bridge_get_query_counter_bits";
extern fn native_get_query_parameter(
    handle: u32,
    id:     u32,
    pname:  u32,
) -> u32 = "webgl_bridge_get_query_parameter";

extern fn native_fence_sync(handle: u32, condition: u32, flags: u32) -> u32 = "webgl_bridge_fence_sync";
extern fn native_delete_sync(handle: u32, id: u32) = "webgl_bridge_delete_sync";
extern fn native_client_wait_sync(
    handle:  u32,
    id:      u32,
    flags:   u32,
    timeout: u64,
) -> u32 = "webgl_bridge_client_wait_sync";
extern fn native_wait_sync(
    handle:  u32,
    id:      u32,
    flags:   u32,
    timeout: u64,
) = "webgl_bridge_wait_sync";
extern fn native_get_sync_parameter(
    handle: u32,
    id:     u32,
    pname:  u32,
) -> u32 = "webgl_bridge_get_sync_parameter";

extern fn native_create_transform_feedback(handle: u32) -> u32 = "webgl_bridge_create_transform_feedback";
extern fn native_delete_transform_feedback(handle: u32, id: u32) = "webgl_bridge_delete_transform_feedback";
extern fn native_bind_transform_feedback(
    handle: u32,
    target: u32,
    id:     u32,
) = "webgl_bridge_bind_transform_feedback";
extern fn native_begin_transform_feedback(
    handle:         u32,
    primitive_mode: u32,
) = "webgl_bridge_begin_transform_feedback";
extern fn native_end_transform_feedback(handle: u32) = "webgl_bridge_end_transform_feedback";
extern fn native_pause_transform_feedback(handle: u32) = "webgl_bridge_pause_transform_feedback";
extern fn native_resume_transform_feedback(handle: u32) = "webgl_bridge_resume_transform_feedback";
extern fn native_transform_feedback_varyings(
    handle:       u32,
    prog_id:      u32,
    count:        i32,
    packed_names: const u8[:],
    buffer_mode:  u32,
) -> i32 = "webgl_bridge_transform_feedback_varyings";
extern fn native_get_transform_feedback_varying(
    handle:   u32,
    prog_id:  u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    dst_name: u8[:],
) -> i32 = "webgl_bridge_get_transform_feedback_varying";
extern fn native_program_tf_varying_count(
    handle:  u32,
    prog_id: u32,
) -> i32 = "webgl_bridge_program_tf_varying_count";
extern fn native_w2_flush(handle: u32) = "webgl_bridge_flush";

// ---- Local validation & packing helpers ------------------------------------

fn require_webgl2(ctx: WebGlContext&) -> bool {
    guard is_webgl2_context(ctx) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    return true;
}

fn is_valid_indexed_buffer_target(target: u32) -> bool {
    return target == GL_UNIFORM_BUFFER || target == GL_TRANSFORM_FEEDBACK_BUFFER;
}

fn is_valid_active_uniform_pname(pname: u32) -> bool {
    return pname == GL_UNIFORM_TYPE || pname == GL_UNIFORM_SIZE ||
        pname == GL_UNIFORM_BLOCK_INDEX || pname == GL_UNIFORM_OFFSET ||
        pname == GL_UNIFORM_ARRAY_STRIDE || pname == GL_UNIFORM_MATRIX_STRIDE ||
        pname == GL_UNIFORM_IS_ROW_MAJOR;
}

fn is_valid_ubo_scalar_pname(pname: u32) -> bool {
    return pname == GL_UNIFORM_BLOCK_BINDING || pname == GL_UNIFORM_BLOCK_DATA_SIZE ||
        pname == GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS ||
        pname == GL_UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER ||
        pname == GL_UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER;
}

fn is_valid_tf_primitive_mode(mode: u32) -> bool {
    return mode == GL_POINTS || mode == GL_LINES || mode == GL_TRIANGLES;
}

fn tfb_is_currently_active(ctx: WebGlContext&) -> bool {
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        return ctx.default_tfb_active;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    return tok && ctx.tfbs[tidx].active;
}

fn validate_indexed_buffer_handle(ctx: WebGlContext&, target: u32, buffer: u32) -> u32, bool {
    if buffer == WEBGL_HANDLE_NONE {
        return 0, true;
    }
    let idx, ok = lookup_buffer(ctx, buffer);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0, false;
    }
    let slot .= ctx.buffers[idx];
    guard !slot.ever_bound_element else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0, false;
    }
    slot.ever_bound = true;
    slot.ever_bound_other = true;
    if slot.target == 0 {
        slot.target = target;
    }
    return slot.native_id, true;
}

fn store_indexed_binding(
    ctx:    WebGlContext&,
    target: u32,
    index:  u32,
    buffer: u32,
    offset: u64,
    size:   u64,
) {
    let i = index as i64;
    if target == GL_UNIFORM_BUFFER {
        ctx.bound_uniform_buffer = buffer;
        ctx.indexed_ubo_buffers[i] = buffer;
        ctx.indexed_ubo_offsets[i] = offset;
        ctx.indexed_ubo_sizes[i] = size;
        return;
    }
    ctx.bound_transform_feedback_buffer = buffer;
    var old_buf: u32 = 0;
    if ctx.bound_tfb != WEBGL_HANDLE_NONE {
        let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
        if tok {
            old_buf = ctx.tfbs[tidx].buffers[i];
            ctx.tfbs[tidx].buffers[i] = buffer;
            ctx.tfbs[tidx].buffer_offsets[i] = offset;
            ctx.tfbs[tidx].buffer_sizes[i] = size;
            if old_buf != 0 && old_buf != buffer {
                maybe_finalize_deleted_buffer(ctx, old_buf);
            }
            return;
        }
    }
    old_buf = ctx.indexed_tfb_buffers[i];
    ctx.indexed_tfb_buffers[i] = buffer;
    ctx.indexed_tfb_offsets[i] = offset;
    ctx.indexed_tfb_sizes[i] = size;
    if old_buf != 0 && old_buf != buffer {
        maybe_finalize_deleted_buffer(ctx, old_buf);
    }
}

fn has_embedded_nul(s: const u8[:]) -> bool {
    for b in s {
        if b == 0 {
            return true;
        }
    }
    return false;
}

fn pack_nul_names_slice(
    names:        const (const u8[:])[:],
    start:        i64,
    count:        i64,
    max_name_len: i64,
    allow_empty:  bool,
    out:          u8[>..]&,
) -> bool {
    if out.len > 0 { out.clear(); }
    for i in count {
        let s = names[start + i];
        if !allow_empty && s.len == 0 {
            return false;
        }
        guard s.len <= max_name_len && !has_embedded_nul(s) else {
            return false;
        }
        if s.len > 0 {
            out.append(s);
        }
        out.push(0);
    }
    return true;
}

// ---- 1. Buffers & Indexed Bindings (WebGL 2.0) -----------------------------

fn copy_buffer_sub_data(
    ctx:          WebGlContext&,
    read_target:  u32,
    write_target: u32,
    read_offset:  u64,
    write_offset: u64,
    size:         u64,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_buffer_target(read_target) && is_valid_buffer_target(write_target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let ridx, rok = lookup_buffer(ctx, bound_buffer_for_target(ctx, read_target));
    let widx, wok = lookup_buffer(ctx, bound_buffer_for_target(ctx, write_target));
    guard rok && wok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let rbuf .= ctx.buffers[ridx];
    let wbuf .= ctx.buffers[widx];
    guard rbuf.ever_bound_element == wbuf.ever_bound_element else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard read_offset <= rbuf.byte_len && size <= rbuf.byte_len - read_offset &&
        write_offset <= wbuf.byte_len && size <= wbuf.byte_len - write_offset else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if ridx == widx && size > 0 {
        let r_end = read_offset + size;
        let w_end = write_offset + size;
        guard r_end <= write_offset || w_end <= read_offset else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return;
        }
    }
    native_copy_buffer_sub_data(
        ctx.native_handle,
        read_target,
        write_target,
        read_offset,
        write_offset,
        size,
    );
}

fn get_buffer_sub_data(
    ctx:             WebGlContext&,
    target:          u32,
    src_byte_offset: u64,
    dst:             u8[:],
) -> bool {
    guard context_ready(ctx) else { return false; }
    guard require_webgl2(ctx) else { return false; }
    guard is_valid_buffer_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER && tfb_is_currently_active(ctx) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let idx, ok = lookup_buffer(ctx, bound_buffer_for_target(ctx, target));
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    let blen = ctx.buffers[idx].byte_len;
    let n = dst.len as u64;
    guard src_byte_offset <= blen && n <= blen - src_byte_offset else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if n == 0 {
        return true;
    }
    let ok_read = native_get_buffer_sub_data(ctx.native_handle, target, src_byte_offset, dst) != 0;
    if !ok_read {
        record_gl_error(ctx, GL_INVALID_OPERATION);
    }
    return ok_read;
}

fn bind_buffer_base(ctx: WebGlContext&, target: u32, index: u32, buffer: u32) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_indexed_buffer_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard index < WEBGL_MAX_INDEXED_BINDINGS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER && tfb_is_currently_active(ctx) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let nid, ok = validate_indexed_buffer_handle(ctx, target, buffer);
    guard ok else { return; }
    store_indexed_binding(ctx, target, index, buffer, 0, 0);
    native_bind_buffer_base(ctx.native_handle, target, index, nid);
}

fn validate_range_alignment(ctx: WebGlContext&, target: u32, offset: u64, size: u64) -> bool {
    guard size > 0 && offset <= 0x7FFFFFFFFFFFFFFF && size <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER {
        guard (offset % 4) == 0 && (size % 4) == 0 else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return false;
        }
        return true;
    }
    let align = native_get_ubo_alignment(ctx.native_handle) as u64;
    guard align == 0 || (offset % align) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return true;
}

fn bind_buffer_range(
    ctx:    WebGlContext&,
    target: u32,
    index:  u32,
    buffer: u32,
    offset: u64,
    size:   u64,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_indexed_buffer_target(target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard index < WEBGL_MAX_INDEXED_BINDINGS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER && tfb_is_currently_active(ctx) {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if buffer == WEBGL_HANDLE_NONE {
        store_indexed_binding(ctx, target, index, 0, 0, 0);
        native_bind_buffer_range(ctx.native_handle, target, index, 0, 0, 0);
        return;
    }
    guard validate_range_alignment(ctx, target, offset, size) else { return; }
    let nid, ok = validate_indexed_buffer_handle(ctx, target, buffer);
    guard ok else { return; }
    store_indexed_binding(ctx, target, index, buffer, offset, size);
    native_bind_buffer_range(ctx.native_handle, target, index, nid, offset, size);
}

fn resolve_retained_buffer_handle(ctx: WebGlContext&, h: u32) -> i64 {
    if h == WEBGL_HANDLE_NONE { return 0; }
    let _, ok = lookup_buffer_retained(ctx, h);
    return if ok { h } else { 0 };
}

fn read_tfb_indexed_param(ctx: WebGlContext&, target: u32, idx: i64) -> i64 {
    if ctx.bound_tfb != WEBGL_HANDLE_NONE {
        let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
        if tok {
            let tf .= ctx.tfbs[tidx];
            if target == GL_TRANSFORM_FEEDBACK_BUFFER_BINDING {
                return resolve_retained_buffer_handle(ctx, tf.buffers[idx]);
            }
            if target == GL_TRANSFORM_FEEDBACK_BUFFER_START { return tf.buffer_offsets[idx] as! i64; }
            return tf.buffer_sizes[idx] as! i64;
        }
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER_BINDING {
        return resolve_retained_buffer_handle(ctx, ctx.indexed_tfb_buffers[idx]);
    }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER_START { return ctx.indexed_tfb_offsets[idx] as! i64; }
    return ctx.indexed_tfb_sizes[idx] as! i64;
}

fn get_indexed_parameter(ctx: WebGlContext&, target: u32, index: u32) -> i64 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard index < WEBGL_MAX_INDEXED_BINDINGS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        ctx.last_query_ok = false;
        return 0;
    }
    let idx = index as i64;
    if target == GL_UNIFORM_BUFFER_BINDING {
        let h = ctx.indexed_ubo_buffers[idx];
        if h == WEBGL_HANDLE_NONE { return 0; }
        let _, ok = lookup_buffer(ctx, h);
        return if ok { h } else { 0 };
    }
    if target == GL_UNIFORM_BUFFER_START { return ctx.indexed_ubo_offsets[idx] as! i64; }
    if target == GL_UNIFORM_BUFFER_SIZE { return ctx.indexed_ubo_sizes[idx] as! i64; }
    if target == GL_TRANSFORM_FEEDBACK_BUFFER_BINDING ||
        target == GL_TRANSFORM_FEEDBACK_BUFFER_START ||
        target == GL_TRANSFORM_FEEDBACK_BUFFER_SIZE {
        return read_tfb_indexed_param(ctx, target, idx);
    }
    record_gl_error(ctx, GL_INVALID_ENUM);
    ctx.last_query_ok = false;
    return 0;
}

fn get_indexed_parameter_u32(ctx: WebGlContext&, target: u32, index: u32) -> u32 {
    return get_indexed_parameter(ctx, target, index) as! u32;
}

fn get_indexed_parameter_i64(ctx: WebGlContext&, target: u32, index: u32) -> i64 {
    return get_indexed_parameter(ctx, target, index);
}

// ---- 2. UBOs & FragData (WebGL 2.0) ----------------------------------------

fn get_uniform_indices(
    ctx:         WebGlContext&,
    program:     u32,
    names:       const (const u8[:])[:],
    out_indices: u32[:],
) -> bool {
    guard context_ready(ctx) else { return false; }
    guard require_webgl2(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard out_indices.len >= names.len else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    var packed: u8[>..] = [];
    let prog_nid = ctx.programs[pidx].native_id;
    let total = names.len;
    let batches = (total + WEBGL2_PACK_BATCH_LIMIT - 1) / WEBGL2_PACK_BATCH_LIMIT;
    for b in batches {
        let pos = b * WEBGL2_PACK_BATCH_LIMIT;
        let rem = total - pos;
        let batch = if rem > WEBGL2_PACK_BATCH_LIMIT { WEBGL2_PACK_BATCH_LIMIT } else { rem };
        guard pack_nul_names_slice(names, pos, batch, WEBGL2_MAX_NAME_BYTES, true, packed) else {
            record_gl_error(ctx, GL_INVALID_VALUE);
            return false;
        }
        let ok_b = native_get_uniform_indices(
            ctx.native_handle,
            prog_nid,
            batch as! i32,
            packed[..],
            out_indices[pos..pos + batch],
        );
        guard ok_b != 0 else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return false;
        }
    }
    return true;
}

fn get_active_uniforms(
    ctx:             WebGlContext&,
    program:         u32,
    uniform_indices: const u32[:],
    pname:           u32,
    out_params:      i32[:],
) -> bool {
    guard context_ready(ctx) else { return false; }
    guard require_webgl2(ctx) else { return false; }
    guard is_valid_active_uniform_pname(pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return false;
    }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    guard out_params.len >= uniform_indices.len else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if uniform_indices.len == 0 {
        return true;
    }
    let res = native_get_active_uniforms(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        uniform_indices,
        pname,
        out_params,
    );
    guard res != 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    return true;
}

fn get_uniform_block_index(ctx: WebGlContext&, program: u32, block_name: const u8[:]) -> u32 {
    guard context_ready(ctx) else { return GL_INVALID_INDEX; }
    guard require_webgl2(ctx) else { return GL_INVALID_INDEX; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return GL_INVALID_INDEX;
    }
    guard block_name.len > 0 else { return GL_INVALID_INDEX; }
    return native_get_uniform_block_index(ctx.native_handle, ctx.programs[pidx].native_id, block_name);
}

fn get_active_uniform_block_parameter(
    ctx:         WebGlContext&,
    program:     u32,
    block_index: u32,
    pname:       u32,
) -> i32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard is_valid_ubo_scalar_pname(pname) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0;
    }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0;
    }
    var val: i32 = 0;
    let res = native_get_active_uniform_block_parameter(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        block_index,
        pname,
        val,
    );
    guard res != 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        ctx.last_query_ok = false;
        return 0;
    }
    return val;
}

fn get_active_uniform_block_indices(
    ctx:         WebGlContext&,
    program:     u32,
    block_index: u32,
    out_indices: u32[:],
) -> i32 {
    guard context_ready(ctx) else { return 0; }
    guard require_webgl2(ctx) else { return 0; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return 0;
    }
    let n = native_get_active_uniform_block_indices(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        block_index,
        out_indices,
    );
    guard n >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return 0;
    }
    return n;
}

fn get_active_uniform_block_name(
    ctx:         WebGlContext&,
    program:     u32,
    block_index: u32,
    out:         u8[>..]&,
) -> bool {
    if out.len > 0 { out.clear(); }
    guard context_ready(ctx) else { return false; }
    guard require_webgl2(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[1024] = [0; 1024];
    let n = native_get_active_uniform_block_name(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        block_index,
        buf[..],
    );
    guard n >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if n > 0 && n <= 1024 {
        out.append(buf[0..n]);
    }
    return true;
}

fn uniform_block_binding(
    ctx:           WebGlContext&,
    program:       u32,
    block_index:   u32,
    block_binding: u32,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard block_binding < WEBGL_MAX_INDEXED_BINDINGS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let res = native_uniform_block_binding(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        block_index,
        block_binding,
    );
    if res == 0 {
        record_gl_error(ctx, GL_INVALID_VALUE);
    }
}

fn get_frag_data_location(ctx: WebGlContext&, program: u32, name: const u8[:]) -> i32 {
    guard context_ready(ctx) else { return -1; }
    guard require_webgl2(ctx) else { return -1; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return -1;
    }
    guard name.len > 0 else { return -1; }
    return native_get_frag_data_location(ctx.native_handle, ctx.programs[pidx].native_id, name);
}

// ---- 3. Instancing, Integer Attribs & Range Draw (WebGL 2.0) ---------------

fn vertex_attrib_divisor(ctx: WebGlContext&, index: u32, divisor: u32) {
    guard context_ready(ctx) else { return; }
    guard is_webgl2_context(ctx) || ctx.ext_instanced_arrays else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            ctx.vaos[vidx].attribs[ai].divisor = divisor;
        }
    } else {
        ctx.default_vao_attribs[ai].divisor = divisor;
    }
    native_vertex_attrib_divisor(ctx.native_handle, index, divisor);
}

fn apply_integer_attrib_state(
    a:         VertexAttribState&,
    buffer:    u32,
    size:      i32,
    data_type: u32,
    stride:    i32,
    offset:    u64,
) {
    a.buffer = buffer;
    a.size = size;
    a.data_type = data_type;
    a.normalized = false;
    a.integer = true;
    a.stride = stride;
    a.offset = offset;
}

fn vertex_attrib_ipointer(
    ctx:       WebGlContext&,
    index:     u32,
    size:      i32,
    data_type: u32,
    stride:    i32,
    offset:    u64,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard index < WEBGL_MAX_VERTEX_ATTRIBS && size >= 1 && size <= 4 &&
        stride >= 0 && stride <= 255 && offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard is_valid_integer_attrib_type(data_type) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let elem_sz = attrib_type_byte_size(data_type);
    guard (ctx.bound_array_buffer != WEBGL_HANDLE_NONE || offset == 0) && elem_sz > 0 &&
        (offset % elem_sz) == 0 && ((stride as u64) % elem_sz) == 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let ai = index as i64;
    if ctx.bound_vao != WEBGL_HANDLE_NONE {
        let vidx, ok = lookup_vao(ctx, ctx.bound_vao);
        if ok {
            apply_integer_attrib_state(
                ctx.vaos[vidx].attribs[ai],
                ctx.bound_array_buffer,
                size,
                data_type,
                stride,
                offset,
            );
        }
    } else {
        apply_integer_attrib_state(
            ctx.default_vao_attribs[ai],
            ctx.bound_array_buffer,
            size,
            data_type,
            stride,
            offset,
        );
    }
    native_vertex_attrib_ipointer(ctx.native_handle, index, size, data_type, stride, offset);
}

fn draw_range_elements(
    ctx:        WebGlContext&,
    mode:       u32,
    start:      u32,
    end:        u32,
    count:      i32,
    index_type: u32,
    offset:     u64,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_draw_mode(mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard end >= start && count >= 0 && offset <= 0x7FFFFFFFFFFFFFFF else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    guard ctx.bound_program != WEBGL_HANDLE_NONE else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard validate_draw_feedback_loop(ctx) else { return; }
    guard validate_draw_elements_vbo_bounds(ctx, count, index_type, offset, 1) else { return; }
    guard (count as u32) <= ctx.limits.max_draw_count else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    native_draw_range_elements(ctx.native_handle, mode, start, end, count, index_type, offset);
}

// ---- 4. Queries (WebGL 2.0) ------------------------------------------------

fn is_valid_begin_query_target(ctx: WebGlContext&, target: u32) -> bool {
    if is_valid_query_target(target) {
        return true;
    }
    return ctx.ext_disjoint_timer_query && target == GL_TIME_ELAPSED_EXT;
}

fn active_query_for_target(ctx: WebGlContext&, target: u32) -> u32 {
    if target == GL_ANY_SAMPLES_PASSED { return ctx.active_query_any_samples; }
    if target == GL_ANY_SAMPLES_PASSED_CONSERVATIVE { return ctx.active_query_any_samples_conservative; }
    if target == GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN { return ctx.active_query_tf_primitives; }
    if target == GL_TIME_ELAPSED_EXT { return ctx.active_query_time_elapsed; }
    return WEBGL_HANDLE_NONE;
}

fn set_active_query_for_target(ctx: WebGlContext&, target: u32, handle: u32) {
    if target == GL_ANY_SAMPLES_PASSED {
        ctx.active_query_any_samples = handle;
    } else if target == GL_ANY_SAMPLES_PASSED_CONSERVATIVE {
        ctx.active_query_any_samples_conservative = handle;
    } else if target == GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN {
        ctx.active_query_tf_primitives = handle;
    } else if target == GL_TIME_ELAPSED_EXT {
        ctx.active_query_time_elapsed = handle;
    }
}

fn has_conflicting_active_query(ctx: WebGlContext&, target: u32) -> bool {
    if target == GL_ANY_SAMPLES_PASSED || target == GL_ANY_SAMPLES_PASSED_CONSERVATIVE {
        return ctx.active_query_any_samples != WEBGL_HANDLE_NONE ||
            ctx.active_query_any_samples_conservative != WEBGL_HANDLE_NONE;
    }
    if target == GL_TIME_ELAPSED_EXT {
        return ctx.active_query_time_elapsed != WEBGL_HANDLE_NONE;
    }
    return ctx.active_query_tf_primitives != WEBGL_HANDLE_NONE;
}

fn clear_active_query_handle(ctx: WebGlContext&, handle: u32) {
    if ctx.active_query_any_samples == handle { ctx.active_query_any_samples = 0; }
    if ctx.active_query_any_samples_conservative == handle {
        ctx.active_query_any_samples_conservative = 0;
    }
    if ctx.active_query_tf_primitives == handle { ctx.active_query_tf_primitives = 0; }
    if ctx.active_query_time_elapsed == handle { ctx.active_query_time_elapsed = 0; }
}

fn create_query(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
    guard require_webgl2(ctx) else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_queries < ctx.limits.max_queries &&
        ctx.live_queries < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_query(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    for &slot, i in ctx.queries {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.ever_bound = false;
            slot.target = 0;
            slot.active = false;
            slot.available = false;
            slot.ended_epoch = 0;
            slot.result = 0;
            slot.result_u64 = 0;
            ctx.live_queries += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.queries.len;
    ctx.queries.push(QuerySlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_queries += 1;
    return encode_handle(idx, 1);
}

fn delete_query(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    guard require_webgl2(ctx) else { return; }
    let idx, ok = lookup_query(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.queries.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    clear_active_query_handle(ctx, handle);
    let slot .= ctx.queries[idx];
    if slot.active {
        native_end_query(ctx.native_handle, slot.target, slot.native_id);
    }
    native_delete_query(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.ever_bound = false;
    slot.target = 0;
    slot.active = false;
    slot.available = false;
    slot.ended_epoch = 0;
    slot.result = 0;
    slot.result_u64 = 0;
    ctx.live_queries -= 1;
}

fn is_query(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) && is_webgl2_context(ctx) else { return false; }
    let idx, ok = lookup_query(ctx, handle);
    return ok && ctx.queries[idx].ever_bound;
}

fn begin_query(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_begin_query_target(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let idx, ok = lookup_query(ctx, handle);
    guard ok && !has_conflicting_active_query(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let slot .= ctx.queries[idx];
    guard !slot.active && (slot.target == 0 || slot.target == target) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    slot.ever_bound = true;
    slot.target = target;
    slot.active = true;
    slot.available = false;
    slot.ended_epoch = 0;
    slot.result = 0;
    slot.result_u64 = 0;
    set_active_query_for_target(ctx, target, handle);
    native_begin_query(ctx.native_handle, target, slot.native_id);
}

fn end_query(ctx: WebGlContext&, target: u32) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_begin_query_target(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let qh = active_query_for_target(ctx, target);
    let idx, ok = lookup_query(ctx, qh);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    set_active_query_for_target(ctx, target, 0);
    let slot .= ctx.queries[idx];
    slot.active = false;
    slot.ended_epoch = ctx.event_loop_epoch;
    if ctx.active_backend == WebGlActiveBackend.SoftwareNull {
        slot.available = true;
        if target == GL_TIME_ELAPSED_EXT {
            slot.result = 1000;
            slot.result_u64 = 1000;
        } else {
            slot.result = 0;
            slot.result_u64 = 0;
        }
    }
    native_end_query(ctx.native_handle, target, slot.native_id);
}

fn get_query(ctx: WebGlContext&, target: u32, pname: u32) -> u32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else {
        ctx.last_query_ok = false;
        return WEBGL_HANDLE_NONE;
    }
    guard require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return WEBGL_HANDLE_NONE;
    }
    if pname == GL_QUERY_COUNTER_BITS_EXT {
        guard ctx.ext_disjoint_timer_query &&
            (target == GL_TIME_ELAPSED_EXT || target == GL_TIMESTAMP_EXT) else {
            record_gl_error(ctx, GL_INVALID_ENUM);
            ctx.last_query_ok = false;
            return 0;
        }
        return native_get_query_counter_bits(ctx.native_handle, target);
    }
    guard pname == GL_CURRENT_QUERY else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return WEBGL_HANDLE_NONE;
    }
    if ctx.ext_disjoint_timer_query && target == GL_TIMESTAMP_EXT {
        return WEBGL_HANDLE_NONE;
    }
    guard is_valid_begin_query_target(ctx, target) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return WEBGL_HANDLE_NONE;
    }
    return active_query_for_target(ctx, target);
}

fn sw_query_result_value(slot: QuerySlot&, pname: u32, is_timer: bool) -> u32 {
    if pname == GL_QUERY_RESULT_AVAILABLE {
        return if slot.available { GL_TRUE } else { GL_FALSE };
    }
    if is_timer && slot.result_u64 != 0 {
        return (slot.result_u64 & 0xFFFFFFFF) as! u32;
    }
    return slot.result;
}

fn get_query_parameter(ctx: WebGlContext&, handle: u32, pname: u32) -> u32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard pname == GL_QUERY_RESULT || pname == GL_QUERY_RESULT_AVAILABLE else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0;
    }
    let idx, ok = lookup_query(ctx, handle);
    guard ok && !ctx.queries[idx].active else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0;
    }
    let slot .= ctx.queries[idx];
    let is_timer = slot.target == GL_TIME_ELAPSED_EXT || slot.target == GL_TIMESTAMP_EXT;
    if is_timer && !ctx.ext_disjoint_timer_query {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0;
    }
    if pname == GL_QUERY_RESULT_AVAILABLE && ctx.defer_async_queries &&
        slot.ended_epoch == ctx.event_loop_epoch {
        return GL_FALSE;
    }
    if ctx.active_backend == WebGlActiveBackend.SoftwareNull {
        return sw_query_result_value(slot, pname, is_timer);
    }
    return native_get_query_parameter(ctx.native_handle, slot.native_id, pname);
}

// ---- 5. Fence Sync (WebGL 2.0) ---------------------------------------------

fn fence_sync(ctx: WebGlContext&, condition: u32, flags: u32) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
    guard require_webgl2(ctx) else { return WEBGL_HANDLE_NONE; }
    guard condition == GL_SYNC_GPU_COMMANDS_COMPLETE else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return WEBGL_HANDLE_NONE;
    }
    guard flags == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return WEBGL_HANDLE_NONE;
    }
    guard ctx.live_syncs < ctx.limits.max_syncs &&
        ctx.live_syncs < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_fence_sync(ctx.native_handle, condition, flags);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let init_status = if ctx.active_backend == WebGlActiveBackend.SoftwareNull {
        GL_SIGNALED
    } else {
        GL_UNSIGNALED
    };
    for &slot, i in ctx.syncs {
        if !slot.alive {
            slot.alive = true;
            slot.native_id = nid;
            slot.condition = condition;
            slot.flags = flags;
            slot.status = init_status;
            slot.created_epoch = ctx.event_loop_epoch;
            ctx.live_syncs += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.syncs.len;
    ctx.syncs.push(SyncSlot {
        alive:         true,
        generation:    1,
        native_id:     nid,
        condition:     condition,
        flags:         flags,
        status:        init_status,
        created_epoch: ctx.event_loop_epoch,
    });
    ctx.live_syncs += 1;
    return encode_handle(idx, 1);
}

fn delete_sync(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    guard require_webgl2(ctx) else { return; }
    let idx, ok = lookup_sync(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.syncs.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    let slot .= ctx.syncs[idx];
    native_delete_sync(ctx.native_handle, slot.native_id);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    slot.native_id = 0;
    slot.status = GL_UNSIGNALED;
    slot.created_epoch = 0;
    ctx.live_syncs -= 1;
}

fn is_sync(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) && is_webgl2_context(ctx) else { return false; }
    let _, ok = lookup_sync(ctx, handle);
    return ok;
}

fn client_wait_sync(ctx: WebGlContext&, handle: u32, flags: u32, timeout: u64) -> u32 {
    guard context_ready(ctx) else { return GL_WAIT_FAILED; }
    guard require_webgl2(ctx) else { return GL_WAIT_FAILED; }
    guard (flags & ~GL_SYNC_FLUSH_COMMANDS_BIT) == 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return GL_WAIT_FAILED;
    }
    guard timeout <= WEBGL2_MAX_CLIENT_WAIT_TIMEOUT_NS else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return GL_WAIT_FAILED;
    }
    let idx, ok = lookup_sync(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return GL_WAIT_FAILED;
    }
    let slot .= ctx.syncs[idx];
    if ctx.defer_async_queries && slot.created_epoch == ctx.event_loop_epoch {
        if (flags & GL_SYNC_FLUSH_COMMANDS_BIT) != 0 {
            native_w2_flush(ctx.native_handle);
        }
        return GL_TIMEOUT_EXPIRED;
    }
    let res = native_client_wait_sync(ctx.native_handle, slot.native_id, flags, timeout);
    if res == GL_ALREADY_SIGNALED || res == GL_CONDITION_SATISFIED {
        slot.status = GL_SIGNALED;
    }
    return res;
}

fn wait_sync(ctx: WebGlContext&, handle: u32, flags: u32, timeout: u64) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard flags == 0 && timeout == GL_TIMEOUT_IGNORED else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let idx, ok = lookup_sync(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    native_wait_sync(ctx.native_handle, ctx.syncs[idx].native_id, flags, timeout);
}

fn get_sync_parameter(ctx: WebGlContext&, handle: u32, pname: u32) -> u32 {
    ctx.last_query_ok = true;
    guard context_ready(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard require_webgl2(ctx) else {
        ctx.last_query_ok = false;
        return 0;
    }
    guard pname == GL_OBJECT_TYPE || pname == GL_SYNC_STATUS ||
        pname == GL_SYNC_CONDITION || pname == GL_SYNC_FLAGS else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        ctx.last_query_ok = false;
        return 0;
    }
    let idx, ok = lookup_sync(ctx, handle);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        ctx.last_query_ok = false;
        return 0;
    }
    let slot .= ctx.syncs[idx];
    if pname == GL_OBJECT_TYPE { return GL_SYNC_FENCE; }
    if pname == GL_SYNC_CONDITION { return slot.condition; }
    if pname == GL_SYNC_FLAGS { return slot.flags; }
    if ctx.defer_async_queries && slot.created_epoch == ctx.event_loop_epoch {
        return GL_UNSIGNALED;
    }
    if ctx.active_backend == WebGlActiveBackend.SoftwareNull {
        return slot.status;
    }
    let st = native_get_sync_parameter(ctx.native_handle, slot.native_id, pname);
    if st != 0 {
        slot.status = st;
    }
    return st;
}

// ---- 6. Transform Feedback (WebGL 2.0) -------------------------------------

fn reset_tfb_slot(slot: TransformFeedbackSlot&, nid: u32) {
    slot.alive = true;
    slot.native_id = nid;
    slot.ever_bound = false;
    slot.active = false;
    slot.paused = false;
    slot.primitive_mode = 0;
    for i in 32 {
        slot.buffers[i] = 0;
        slot.buffer_offsets[i] = 0;
        slot.buffer_sizes[i] = 0;
    }
}

fn create_transform_feedback(ctx: WebGlContext&) -> u32 {
    guard context_ready(ctx) else { return WEBGL_HANDLE_NONE; }
    guard require_webgl2(ctx) else { return WEBGL_HANDLE_NONE; }
    guard ctx.live_tfbs < ctx.limits.max_tfbs &&
        ctx.live_tfbs < WEBGL_MAX_SLOTS_PER_KIND else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    let nid = native_create_transform_feedback(ctx.native_handle);
    guard nid != 0 else {
        record_gl_error(ctx, GL_OUT_OF_MEMORY);
        return WEBGL_HANDLE_NONE;
    }
    for &slot, i in ctx.tfbs {
        if !slot.alive {
            reset_tfb_slot(slot, nid);
            ctx.live_tfbs += 1;
            return encode_handle(i, slot.generation);
        }
    }
    let idx = ctx.tfbs.len;
    ctx.tfbs.push(TransformFeedbackSlot { alive: true, generation: 1, native_id: nid, .. });
    ctx.live_tfbs += 1;
    return encode_handle(idx, 1);
}

fn delete_transform_feedback(ctx: WebGlContext&, handle: u32) {
    guard context_ready(ctx) && handle != WEBGL_HANDLE_NONE else { return; }
    guard require_webgl2(ctx) else { return; }
    let idx, ok = lookup_tfb(ctx, handle);
    guard ok else {
        if !is_same_ctx_deleted_handle(handle, ctx.tfbs.len) {
            record_gl_error(ctx, GL_INVALID_OPERATION);
        }
        return;
    }
    guard !ctx.tfbs[idx].active else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_tfb == handle {
        ctx.bound_tfb = 0;
        native_bind_transform_feedback(ctx.native_handle, GL_TRANSFORM_FEEDBACK, 0);
    }
    var attached: u32[32] = [0; 32];
    for i in 32 {
        attached[i] = ctx.tfbs[idx].buffers[i];
    }
    let slot .= ctx.tfbs[idx];
    native_delete_transform_feedback(ctx.native_handle, slot.native_id);
    reset_tfb_slot(slot, 0);
    slot.alive = false;
    slot.generation = next_generation(slot.generation);
    ctx.live_tfbs -= 1;
    for i in 32 {
        if attached[i] != WEBGL_HANDLE_NONE {
            maybe_finalize_deleted_buffer(ctx, attached[i]);
        }
    }
}

fn is_transform_feedback(ctx: WebGlContext&, handle: u32) -> bool {
    guard context_ready(ctx) && is_webgl2_context(ctx) else { return false; }
    let idx, ok = lookup_tfb(ctx, handle);
    return ok && ctx.tfbs[idx].ever_bound;
}

fn bind_transform_feedback(ctx: WebGlContext&, target: u32, handle: u32) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard target == GL_TRANSFORM_FEEDBACK else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    guard !is_tfb_active_unpaused(ctx) else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    var nid: u32 = 0;
    if handle != WEBGL_HANDLE_NONE {
        let idx, ok = lookup_tfb(ctx, handle);
        guard ok else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.tfbs[idx].ever_bound = true;
        nid = ctx.tfbs[idx].native_id;
    }
    ctx.bound_tfb = handle;
    native_bind_transform_feedback(ctx.native_handle, target, nid);
}

fn begin_transform_feedback(ctx: WebGlContext&, primitive_mode: u32) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard is_valid_tf_primitive_mode(primitive_mode) else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let pidx, pok = lookup_program(ctx, ctx.bound_program);
    guard pok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let tf_cnt = native_program_tf_varying_count(ctx.native_handle, ctx.programs[pidx].native_id);
    guard tf_cnt > 0 else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        guard !ctx.default_tfb_active else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.default_tfb_active = true;
        ctx.default_tfb_paused = false;
        ctx.default_tfb_primitive_mode = primitive_mode;
        native_begin_transform_feedback(ctx.native_handle, primitive_mode);
        return;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    guard tok && !ctx.tfbs[tidx].active else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let tf .= ctx.tfbs[tidx];
    tf.active = true;
    tf.paused = false;
    tf.primitive_mode = primitive_mode;
    native_begin_transform_feedback(ctx.native_handle, primitive_mode);
}

fn end_transform_feedback(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        guard ctx.default_tfb_active else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.default_tfb_active = false;
        ctx.default_tfb_paused = false;
        ctx.default_tfb_primitive_mode = 0;
        native_end_transform_feedback(ctx.native_handle);
        return;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    guard tok && ctx.tfbs[tidx].active else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    let tf .= ctx.tfbs[tidx];
    tf.active = false;
    tf.paused = false;
    tf.primitive_mode = 0;
    native_end_transform_feedback(ctx.native_handle);
}

fn pause_transform_feedback(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        guard ctx.default_tfb_active && !ctx.default_tfb_paused else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.default_tfb_paused = true;
        native_pause_transform_feedback(ctx.native_handle);
        return;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    guard tok && ctx.tfbs[tidx].active && !ctx.tfbs[tidx].paused else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.tfbs[tidx].paused = true;
    native_pause_transform_feedback(ctx.native_handle);
}

fn resume_transform_feedback(ctx: WebGlContext&) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    if ctx.bound_tfb == WEBGL_HANDLE_NONE {
        guard ctx.default_tfb_active && ctx.default_tfb_paused else {
            record_gl_error(ctx, GL_INVALID_OPERATION);
            return;
        }
        ctx.default_tfb_paused = false;
        native_resume_transform_feedback(ctx.native_handle);
        return;
    }
    let tidx, tok = lookup_tfb(ctx, ctx.bound_tfb);
    guard tok && ctx.tfbs[tidx].active && ctx.tfbs[tidx].paused else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    ctx.tfbs[tidx].paused = false;
    native_resume_transform_feedback(ctx.native_handle);
}

fn transform_feedback_varyings(
    ctx:         WebGlContext&,
    program:     u32,
    varyings:    const (const u8[:])[:],
    buffer_mode: u32,
) {
    guard context_ready(ctx) else { return; }
    guard require_webgl2(ctx) else { return; }
    guard buffer_mode == GL_INTERLEAVED_ATTRIBS || buffer_mode == GL_SEPARATE_ATTRIBS else {
        record_gl_error(ctx, GL_INVALID_ENUM);
        return;
    }
    let pidx, ok = lookup_program(ctx, program);
    guard ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return;
    }
    guard varyings.len >= 0 && varyings.len <= WEBGL2_MAX_TF_VARYINGS else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    var packed: u8[>..] = [];
    guard pack_nul_names_slice(
        varyings,
        0,
        varyings.len,
        WEBGL2_MAX_TF_NAME_BYTES,
        false,
        packed,
    ) else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return;
    }
    let p .= ctx.programs[pidx];
    p.tf_buffer_mode = buffer_mode;
    p.tf_varying_count = varyings.len as! u32;
    let _ = native_transform_feedback_varyings(
        ctx.native_handle,
        p.native_id,
        varyings.len as! i32,
        packed[..],
        buffer_mode,
    );
}

fn get_transform_feedback_varying(
    ctx:      WebGlContext&,
    program:  u32,
    index:    u32,
    out_size: i32&,
    out_type: u32&,
    out_name: u8[>..]&,
) -> bool {
    if out_name.len > 0 { out_name.clear(); }
    out_size = 0;
    out_type = 0;
    guard context_ready(ctx) else { return false; }
    guard require_webgl2(ctx) else { return false; }
    let pidx, ok = lookup_program(ctx, program);
    guard ok && ctx.programs[pidx].link_ok else {
        record_gl_error(ctx, GL_INVALID_OPERATION);
        return false;
    }
    var buf: u8[256] = [0; 256];
    let n = native_get_transform_feedback_varying(
        ctx.native_handle,
        ctx.programs[pidx].native_id,
        index,
        out_size,
        out_type,
        buf[..],
    );
    guard n >= 0 else {
        record_gl_error(ctx, GL_INVALID_VALUE);
        return false;
    }
    if n > 0 && n <= 256 {
        out_name.append(buf[0..n]);
    }
    return true;
}
