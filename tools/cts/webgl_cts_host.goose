// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Persistent stdin/stdout WebGL 1.0/2.0 command host for running unmodified
// Khronos WebGL Conformance Test Suite tests directly through goose-webgl
// (`gl/*.goose` + `shim/*.c` + live ANGLE DLLs in `vendor/angle`).
//
// Protocol:
//   Request:  <slot_id>\t<cmd>[\t<arg>...] \n
//             or meta commands: PING | QUIT | CREATE\t... | DESTROY\t<slot> |
//             RESIZE\t<slot>\t<w>\t<h> | MAKE_CURRENT\t<slot> | END_FRAME\t<slot>
//   Response: OK[\t<field>...] \n   or   ERR\t<reason> \n
//   Strings & binary/typed-array payloads are base64-encoded (LE for typed arrays).
import base64;
import binary;
import os;
import std;
import webgl from "../..";

// ---- Parsing helpers -------------------------------------------------------

fn p_i32(toks: const (const u8[:])[:], idx: i64) -> i32 {
    if idx >= toks.len { return 0; }
    let v, ok = parse_int(toks[idx]);
    return if ok { v as! i32 } else { 0 };
}

fn p_u32(toks: const (const u8[:])[:], idx: i64) -> u32 {
    if idx >= toks.len { return 0; }
    let v, ok = parse_uint(toks[idx]);
    if ok { return v as! u32; }
    let iv, iok = parse_int(toks[idx]);
    return if iok { iv as! u32 } else { 0 };
}

fn p_i64(toks: const (const u8[:])[:], idx: i64) -> i64 {
    if idx >= toks.len { return 0; }
    let v, ok = parse_int(toks[idx]);
    return if ok { v } else { 0 };
}

fn p_u64(toks: const (const u8[:])[:], idx: i64) -> u64 {
    if idx >= toks.len { return 0; }
    let v, ok = parse_uint(toks[idx]);
    if ok { return v; }
    let iv, iok = parse_int(toks[idx]);
    return if iok { iv as! u64 } else { 0 };
}

fn p_f32(toks: const (const u8[:])[:], idx: i64) -> f32 {
    if idx >= toks.len { return 0.0; }
    let v, ok = parse_flt(toks[idx]);
    return if ok { v as! f32 } else { 0.0 };
}

fn p_bool(toks: const (const u8[:])[:], idx: i64) -> bool {
    return p_i32(toks, idx) != 0;
}

fn p_b64_bytes(toks: const (const u8[:])[:], idx: i64, out: u8[>..]&) {
    if out.len > 0 { out.clear(); }
    if idx >= toks.len { return; }
    let s = toks[idx];
    if s.len == 0 { return; }
    let _ = base64::decode(out, s);
}

fn p_b64_f32s(toks: const (const u8[:])[:], idx: i64, out: f32[>..]&) {
    if out.len > 0 { out.clear(); }
    var raw: u8[>..] = [];
    p_b64_bytes(toks, idx, raw);
    let n = raw.len / 4;
    for i in n {
        let v, _ = binary::read_f32le(raw[..], i * 4);
        out.push(v);
    }
}

fn p_b64_i32s(toks: const (const u8[:])[:], idx: i64, out: i32[>..]&) {
    if out.len > 0 { out.clear(); }
    var raw: u8[>..] = [];
    p_b64_bytes(toks, idx, raw);
    let n = raw.len / 4;
    for i in n {
        let v, _ = binary::read_i32le(raw[..], i * 4);
        out.push(v);
    }
}

fn p_b64_u32s(toks: const (const u8[:])[:], idx: i64, out: u32[>..]&) {
    if out.len > 0 { out.clear(); }
    var raw: u8[>..] = [];
    p_b64_bytes(toks, idx, raw);
    let n = raw.len / 4;
    for i in n {
        let v, _ = binary::read_u32le(raw[..], i * 4);
        out.push(v);
    }
}

fn p_b64_u64s(toks: const (const u8[:])[:], idx: i64, out: u64[>..]&) {
    if out.len > 0 { out.clear(); }
    var raw: u8[>..] = [];
    p_b64_bytes(toks, idx, raw);
    let n = raw.len / 8;
    for i in n {
        let v, _ = binary::read_u64le(raw[..], i * 8);
        out.push(v);
    }
}

// ---- Response helpers ------------------------------------------------------

fn send_line(buf: u8[>..]&) {
    buf.push('\n');
    write_stdout(buf[..]);
    flush_stdout();
}

fn reply_ok() {
    write_stdout("OK\n");
    flush_stdout();
}

fn reply_err(msg: const u8[:]) {
    var out: u8[>..] = [];
    out.append("ERR\t");
    out.append(msg);
    send_line(out);
}

fn reply_i64(v: i64) {
    var out: u8[>..] = [];
    out.append("OK\t");
    format_int(out, v, 10, 0, ' ');
    send_line(out);
}

fn reply_u64(v: u64) {
    var out: u8[>..] = [];
    out.append("OK\t");
    format_uint(out, v, 10, 0, ' ');
    send_line(out);
}

fn reply_bool(v: bool) {
    write_stdout(if v { "OK\t1\n" } else { "OK\t0\n" });
    flush_stdout();
}

fn reply_opt_i64(ok: bool, v: i64) {
    if !ok {
        write_stdout("OK\t0\n");
        flush_stdout();
        return;
    }
    var out: u8[>..] = [];
    out.append("OK\t1\t");
    format_int(out, v, 10, 0, ' ');
    send_line(out);
}

fn reply_opt_u64(ok: bool, v: u64) {
    if !ok {
        write_stdout("OK\t0\n");
        flush_stdout();
        return;
    }
    var out: u8[>..] = [];
    out.append("OK\t1\t");
    format_uint(out, v, 10, 0, ' ');
    send_line(out);
}

fn reply_opt_f32(ok: bool, v: f32) {
    if !ok {
        write_stdout("OK\t0\n");
        flush_stdout();
        return;
    }
    var out: u8[>..] = [];
    out.append("OK\t1\t");
    format_uint(out, binary::bits_of_f32(v), 10, 0, ' ');
    send_line(out);
}

fn reply_opt_bool(ok: bool, v: bool) {
    if !ok {
        write_stdout("OK\t0\n");
        flush_stdout();
        return;
    }
    write_stdout(if v { "OK\t1\t1\n" } else { "OK\t1\t0\n" });
    flush_stdout();
}

fn reply_b64(data: const u8[:]) {
    var out: u8[>..] = [];
    out.append("OK\t");
    if data.len > 0 {
        base64::encode(out, data);
    }
    send_line(out);
}

fn reply_ok_flag_b64(ok: bool, data: const u8[:]) {
    var out: u8[>..] = [];
    out.append(if ok { "OK\t1\t" } else { "OK\t0\t" });
    if data.len > 0 {
        base64::encode(out, data);
    }
    send_line(out);
}

fn reply_f32s_b64(ok: bool, vals: const f32[:]) {
    var raw: u8[>..] = [];
    for v in vals {
        binary::write_f32le(raw, v);
    }
    reply_ok_flag_b64(ok, raw[..]);
}

fn reply_i32s_b64(ok: bool, vals: const i32[:]) {
    var raw: u8[>..] = [];
    for v in vals {
        binary::write_i32le(raw, v);
    }
    reply_ok_flag_b64(ok, raw[..]);
}

fn reply_u32s_b64(ok: bool, vals: const u32[:]) {
    var raw: u8[>..] = [];
    for v in vals {
        binary::write_u32le(raw, v);
    }
    reply_ok_flag_b64(ok, raw[..]);
}

// ---- Command category dispatchers ------------------------------------------

fn handle_lifecycle(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "CREATE" {
        if ctx.initialized {
            webgl::webgl_destroy_context(ctx);
        }
        let w = p_u32(toks, 2);
        let h = p_u32(toks, 3);
        let backend_str = if toks.len > 4 { toks[4] } else { "auto" };
        var lib_dir: u8[>..] = [];
        p_b64_bytes(toks, 5, lib_dir);
        let attrs = webgl::WebGlContextAttributes {
            alpha:                            if toks.len > 6 { p_bool(toks, 6) } else { true },
            depth:                            if toks.len > 7 { p_bool(toks, 7) } else { true },
            stencil:                          if toks.len > 8 { p_bool(toks, 8) } else { true },
            antialias:                        if toks.len > 9 { p_bool(toks, 9) } else { false },
            premultiplied_alpha:              if toks.len > 10 { p_bool(toks, 10) } else { true },
            preserve_drawing_buffer:          if toks.len > 11 { p_bool(toks, 11) } else { false },
            fail_if_major_performance_caveat: if toks.len > 12 { p_bool(toks, 12) } else { false },
            desynchronized:                   if toks.len > 13 { p_bool(toks, 13) } else { false },
        };
        let webgl_version: u32 = if toks.len > 14 { p_u32(toks, 14) } else { 2 };
        let backend = if backend_str == "software" {
            webgl::WebGlBackend.SoftwareNull
        } else {
            webgl::WebGlBackend.AutoAngle
        };
        let err = webgl::webgl_create_context(
            ctx,
            w,
            h,
            backend,
            webgl::WebGlLimits { .. },
            lib_dir[..],
            attrs,
            webgl::WebGlAnglePlatform.Auto,
            webgl_version,
        );
        if err != webgl::WebGlError.Ok {
            reply_err(webgl::webgl_error_name(err));
            return true;
        }
        ctx.defer_async_queries = true;
        var out: u8[>..] = [];
        out.append("OK\t");
        out.append(webgl::webgl_active_backend_name(ctx.active_backend));
        send_line(out);
        return true;
    }
    if cmd == "get_error" {
        reply_u64(webgl::get_error(ctx));
        return true;
    }
    if cmd == "TICK_EPOCH" {
        webgl::webgl_tick_event_loop(ctx);
        reply_ok();
        return true;
    }
    if cmd == "RECORD_ERROR" {
        if ctx.initialized && !ctx.context_lost {
            webgl::record_gl_error(ctx, p_u32(toks, 2));
        }
        reply_ok();
        return true;
    }
    if cmd == "DESTROY" {
        webgl::webgl_destroy_context(ctx);
        reply_ok();
        return true;
    }
    if cmd == "RESIZE" {
        let err = webgl::webgl_resize(ctx, p_u32(toks, 2), p_u32(toks, 3));
        if err != webgl::WebGlError.Ok {
            reply_err(webgl::webgl_error_name(err));
            return true;
        }
        reply_ok();
        return true;
    }
    if cmd == "MAKE_CURRENT" {
        let err = webgl::webgl_make_current(ctx);
        if err != webgl::WebGlError.Ok {
            reply_err(webgl::webgl_error_name(err));
            return true;
        }
        reply_ok();
        return true;
    }
    if cmd == "END_FRAME" {
        webgl::webgl_end_frame(ctx);
        reply_ok();
        return true;
    }
    if cmd == "get_context_attributes" {
        if webgl::is_context_lost(ctx) {
            write_stdout("OK\t0\n");
            flush_stdout();
            return true;
        }
        let a = webgl::get_context_attributes(ctx);
        var out: u8[>..] = [];
        out.append("OK\t1");
        out.append(if a.alpha { "\t1" } else { "\t0" });
        out.append(if a.depth { "\t1" } else { "\t0" });
        out.append(if a.stencil { "\t1" } else { "\t0" });
        out.append(if a.antialias { "\t1" } else { "\t0" });
        out.append(if a.premultiplied_alpha { "\t1" } else { "\t0" });
        out.append(if a.preserve_drawing_buffer { "\t1" } else { "\t0" });
        out.append(if a.fail_if_major_performance_caveat { "\t1" } else { "\t0" });
        out.append(if a.desynchronized { "\t1" } else { "\t0" });
        send_line(out);
        return true;
    }
    if cmd == "is_context_lost" {
        reply_bool(webgl::is_context_lost(ctx));
        return true;
    }
    if cmd == "get_supported_extensions" {
        var ext: u8[>..] = [];
        let ok = webgl::get_supported_extensions(ctx, ext);
        reply_ok_flag_b64(ok, ext[..]);
        return true;
    }
    if cmd == "get_extension" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 2, name);
        reply_bool(webgl::get_extension(ctx, name[..]));
        return true;
    }
    if cmd == "flush" { webgl::flush(ctx); reply_ok(); return true; }
    if cmd == "finish" { webgl::finish(ctx); reply_ok(); return true; }
    if cmd == "hint" { webgl::hint(ctx, p_u32(toks, 2), p_u32(toks, 3)); reply_ok(); return true; }
    if cmd == "pixel_storei" {
        webgl::pixel_storei(ctx, p_u32(toks, 2), p_i32(toks, 3));
        reply_ok();
        return true;
    }
    return false;
}

fn handle_pipeline(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "viewport" {
        webgl::viewport(ctx, p_i32(toks, 2), p_i32(toks, 3), p_i32(toks, 4), p_i32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "scissor" {
        webgl::scissor(ctx, p_i32(toks, 2), p_i32(toks, 3), p_i32(toks, 4), p_i32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "clear_color" {
        webgl::clear_color(ctx, p_f32(toks, 2), p_f32(toks, 3), p_f32(toks, 4), p_f32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "clear_depth" {
        webgl::clear_depth(ctx, p_f32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "clear_stencil" {
        webgl::clear_stencil(ctx, p_i32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "clear" {
        webgl::clear(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "enable" { webgl::enable(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "disable" { webgl::disable(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "is_enabled" { reply_bool(webgl::is_enabled(ctx, p_u32(toks, 2))); return true; }
    if cmd == "color_mask" {
        webgl::color_mask(ctx, p_bool(toks, 2), p_bool(toks, 3), p_bool(toks, 4), p_bool(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "depth_mask" { webgl::depth_mask(ctx, p_bool(toks, 2)); reply_ok(); return true; }
    if cmd == "stencil_mask" { webgl::stencil_mask(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "stencil_mask_separate" {
        webgl::stencil_mask_separate(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "blend_color" {
        webgl::blend_color(ctx, p_f32(toks, 2), p_f32(toks, 3), p_f32(toks, 4), p_f32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "blend_equation" {
        webgl::blend_equation(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "blend_equation_separate" {
        webgl::blend_equation_separate(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "blend_func" {
        webgl::blend_func(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "blend_func_separate" {
        webgl::blend_func_separate(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
        );
        reply_ok();
        return true;
    }
    if cmd == "depth_func" { webgl::depth_func(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "depth_range" {
        webgl::depth_range(ctx, p_f32(toks, 2), p_f32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "cull_face" { webgl::cull_face(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "front_face" { webgl::front_face(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "line_width" { webgl::line_width(ctx, p_f32(toks, 2)); reply_ok(); return true; }
    if cmd == "polygon_offset" {
        webgl::polygon_offset(ctx, p_f32(toks, 2), p_f32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "sample_coverage" {
        webgl::sample_coverage(ctx, p_f32(toks, 2), p_bool(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "stencil_func" {
        webgl::stencil_func(ctx, p_u32(toks, 2), p_i32(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "stencil_func_separate" {
        webgl::stencil_func_separate(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_i32(toks, 4),
            p_u32(toks, 5),
        );
        reply_ok();
        return true;
    }
    if cmd == "stencil_op" {
        webgl::stencil_op(ctx, p_u32(toks, 2), p_u32(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "stencil_op_separate" {
        webgl::stencil_op_separate(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
        );
        reply_ok();
        return true;
    }
    return false;
}

fn handle_buffers_and_vaos(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "create_buffer" { reply_u64(webgl::create_buffer(ctx)); return true; }
    if cmd == "delete_buffer" { webgl::delete_buffer(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "is_buffer" { reply_bool(webgl::is_buffer(ctx, p_u32(toks, 2))); return true; }
    if cmd == "bind_buffer" {
        webgl::bind_buffer(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "buffer_data" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 3, data);
        webgl::buffer_data(ctx, p_u32(toks, 2), data[..], p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "buffer_data_alloc" {
        webgl::buffer_data_alloc(ctx, p_u32(toks, 2), p_u64(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "buffer_sub_data" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 4, data);
        webgl::buffer_sub_data(ctx, p_u32(toks, 2), p_u64(toks, 3), data[..]);
        reply_ok();
        return true;
    }
    if cmd == "get_buffer_parameter" {
        let v = webgl::get_buffer_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "copy_buffer_sub_data" {
        webgl::copy_buffer_sub_data(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u64(toks, 4),
            p_u64(toks, 5),
            p_u64(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "get_buffer_sub_data" {
        let len = p_i64(toks, 4);
        var dst: u8[>..] = [];
        if len > 0 { dst.resize(len, 0); }
        let ok = webgl::get_buffer_sub_data(ctx, p_u32(toks, 2), p_u64(toks, 3), dst[..]);
        reply_ok_flag_b64(ok, dst[..]);
        return true;
    }
    if cmd == "bind_buffer_base" {
        webgl::bind_buffer_base(ctx, p_u32(toks, 2), p_u32(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "bind_buffer_range" {
        webgl::bind_buffer_range(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u64(toks, 5),
            p_u64(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "get_indexed_parameter" {
        let v = webgl::get_indexed_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "create_vertex_array" { reply_u64(webgl::create_vertex_array(ctx)); return true; }
    if cmd == "delete_vertex_array" {
        webgl::delete_vertex_array(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_vertex_array" {
        reply_bool(webgl::is_vertex_array(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "bind_vertex_array" {
        webgl::bind_vertex_array(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "enable_vertex_attrib_array" {
        webgl::enable_vertex_attrib_array(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "disable_vertex_attrib_array" {
        webgl::disable_vertex_attrib_array(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_pointer" {
        webgl::vertex_attrib_pointer(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_bool(toks, 5),
            p_i32(toks, 6),
            p_u64(toks, 7),
        );
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_ipointer" {
        webgl::vertex_attrib_ipointer(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_u64(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_divisor" {
        webgl::vertex_attrib_divisor(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib1f" {
        webgl::vertex_attrib1f(ctx, p_u32(toks, 2), p_f32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib2f" {
        webgl::vertex_attrib2f(ctx, p_u32(toks, 2), p_f32(toks, 3), p_f32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib3f" {
        webgl::vertex_attrib3f(ctx, p_u32(toks, 2), p_f32(toks, 3), p_f32(toks, 4), p_f32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib4f" {
        webgl::vertex_attrib4f(
            ctx,
            p_u32(toks, 2),
            p_f32(toks, 3),
            p_f32(toks, 4),
            p_f32(toks, 5),
            p_f32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib1fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::vertex_attrib1fv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib2fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::vertex_attrib2fv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib3fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::vertex_attrib3fv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib4fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::vertex_attrib4fv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_i4i" {
        webgl::vertex_attrib_i4i(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_i4iv" {
        var v: i32[>..] = [];
        p_b64_i32s(toks, 3, v);
        webgl::vertex_attrib_i4iv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_i4ui" {
        webgl::vertex_attrib_i4ui(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
            p_u32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "vertex_attrib_i4uiv" {
        var v: u32[>..] = [];
        p_b64_u32s(toks, 3, v);
        webgl::vertex_attrib_i4uiv(ctx, p_u32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "get_vertex_attrib_i32" {
        let v = webgl::get_vertex_attrib_i32(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_vertex_attrib_fv" {
        var dst: f32[4] = [0.0; 4];
        let ok = webgl::get_vertex_attrib_fv(ctx, p_u32(toks, 2), p_u32(toks, 3), dst[..]);
        reply_f32s_b64(ok, dst[..]);
        return true;
    }
    if cmd == "get_vertex_attrib_iv" {
        var dst: i32[4] = [0; 4];
        let ok = webgl::get_vertex_attrib_iv(ctx, p_u32(toks, 2), p_u32(toks, 3), dst[..]);
        reply_i32s_b64(ok, dst[..]);
        return true;
    }
    if cmd == "get_vertex_attrib_uiv" {
        var dst: u32[4] = [0; 4];
        let ok = webgl::get_vertex_attrib_uiv(ctx, p_u32(toks, 2), p_u32(toks, 3), dst[..]);
        reply_u32s_b64(ok, dst[..]);
        return true;
    }
    if cmd == "get_vertex_attrib_offset" {
        reply_u64(webgl::get_vertex_attrib_offset(ctx, p_u32(toks, 2), p_u32(toks, 3)));
        return true;
    }
    return false;
}

fn handle_shaders_programs(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "create_shader" { reply_u64(webgl::create_shader(ctx, p_u32(toks, 2))); return true; }
    if cmd == "delete_shader" { webgl::delete_shader(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "is_shader" { reply_bool(webgl::is_shader(ctx, p_u32(toks, 2))); return true; }
    if cmd == "shader_source" {
        var src: u8[>..] = [];
        p_b64_bytes(toks, 3, src);
        webgl::shader_source(ctx, p_u32(toks, 2), src[..]);
        reply_ok();
        return true;
    }
    if cmd == "compile_shader" {
        reply_bool(webgl::compile_shader(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "get_shader_info_log" {
        var log: u8[>..] = [];
        let ok = webgl::get_shader_info_log(ctx, p_u32(toks, 2), log);
        reply_ok_flag_b64(ok, log[..]);
        return true;
    }
    if cmd == "get_shader_parameter" {
        let v = webgl::get_shader_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_shader_precision_format" {
        var rmin: i32 = 0;
        var rmax: i32 = 0;
        var prec: i32 = 0;
        let ok = webgl::get_shader_precision_format(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            rmin,
            rmax,
            prec,
        );
        var out: u8[>..] = [];
        out.append(if ok { "OK\t1\t" } else { "OK\t0\t" });
        format_int(out, rmin, 10, 0, ' ');
        out.push('\t');
        format_int(out, rmax, 10, 0, ' ');
        out.push('\t');
        format_int(out, prec, 10, 0, ' ');
        send_line(out);
        return true;
    }
    if cmd == "get_shader_source" {
        var src: u8[>..] = [];
        let ok = webgl::get_shader_source(ctx, p_u32(toks, 2), src);
        reply_ok_flag_b64(ok, src[..]);
        return true;
    }
    if cmd == "create_program" { reply_u64(webgl::create_program(ctx)); return true; }
    if cmd == "delete_program" {
        webgl::delete_program(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_program" { reply_bool(webgl::is_program(ctx, p_u32(toks, 2))); return true; }
    if cmd == "attach_shader" {
        webgl::attach_shader(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "detach_shader" {
        webgl::detach_shader(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "bind_attrib_location" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 4, name);
        webgl::bind_attrib_location(ctx, p_u32(toks, 2), p_u32(toks, 3), name[..]);
        reply_ok();
        return true;
    }
    if cmd == "link_program" { reply_bool(webgl::link_program(ctx, p_u32(toks, 2))); return true; }
    if cmd == "validate_program" {
        reply_bool(webgl::validate_program(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "get_program_info_log" {
        var log: u8[>..] = [];
        let ok = webgl::get_program_info_log(ctx, p_u32(toks, 2), log);
        reply_ok_flag_b64(ok, log[..]);
        return true;
    }
    if cmd == "get_program_parameter" {
        let v = webgl::get_program_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_attached_shaders" {
        var out_h: u32[8] = [0; 8];
        let n = webgl::get_attached_shaders(ctx, p_u32(toks, 2), out_h[..]);
        if n < 0 {
            reply_u32s_b64(false, out_h[0..0]);
        } else {
            reply_u32s_b64(true, out_h[0..n]);
        }
        return true;
    }
    if cmd == "use_program" { webgl::use_program(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "get_attrib_location" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 3, name);
        reply_i64(webgl::get_attrib_location(ctx, p_u32(toks, 2), name[..]));
        return true;
    }
    if cmd == "get_uniform_location" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 3, name);
        reply_i64(webgl::get_uniform_location(ctx, p_u32(toks, 2), name[..]));
        return true;
    }
    if cmd == "get_frag_data_location" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 3, name);
        reply_i64(webgl::get_frag_data_location(ctx, p_u32(toks, 2), name[..]));
        return true;
    }
    if cmd == "get_active_attrib" {
        var sz:   i32     = 0;
        var ty:   u32     = 0;
        var name: u8[>..] = [];
        let ok = webgl::get_active_attrib(ctx, p_u32(toks, 2), p_u32(toks, 3), sz, ty, name);
        var out: u8[>..] = [];
        out.append(if ok { "OK\t1\t" } else { "OK\t0\t" });
        format_int(out, sz, 10, 0, ' ');
        out.push('\t');
        format_uint(out, ty, 10, 0, ' ');
        out.push('\t');
        if name.len > 0 { base64::encode(out, name[..]); }
        send_line(out);
        return true;
    }
    if cmd == "get_active_uniform" {
        var sz:   i32     = 0;
        var ty:   u32     = 0;
        var name: u8[>..] = [];
        let ok = webgl::get_active_uniform(ctx, p_u32(toks, 2), p_u32(toks, 3), sz, ty, name);
        var out: u8[>..] = [];
        out.append(if ok { "OK\t1\t" } else { "OK\t0\t" });
        format_int(out, sz, 10, 0, ' ');
        out.push('\t');
        format_uint(out, ty, 10, 0, ' ');
        out.push('\t');
        if name.len > 0 { base64::encode(out, name[..]); }
        send_line(out);
        return true;
    }
    if cmd == "get_uniform_fv" {
        let count = p_i64(toks, 4);
        var dst: f32[>..] = [];
        if count > 0 { dst.resize(count, 0.0); }
        let ok = webgl::get_uniform_fv(ctx, p_u32(toks, 2), p_i32(toks, 3), dst[..]);
        reply_f32s_b64(ok, dst[..]);
        return true;
    }
    if cmd == "get_uniform_iv" {
        let count = p_i64(toks, 4);
        var dst: i32[>..] = [];
        if count > 0 { dst.resize(count, 0); }
        let ok = webgl::get_uniform_iv(ctx, p_u32(toks, 2), p_i32(toks, 3), dst[..]);
        reply_i32s_b64(ok, dst[..]);
        return true;
    }
    if cmd == "get_uniform_uiv" {
        let count = p_i64(toks, 4);
        var dst: u32[>..] = [];
        if count > 0 { dst.resize(count, 0); }
        let ok = webgl::get_uniform_uiv(ctx, p_u32(toks, 2), p_i32(toks, 3), dst[..]);
        reply_u32s_b64(ok, dst[..]);
        return true;
    }
    return false;
}

fn handle_uniforms_and_ubos(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "uniform1i" { webgl::uniform1i(ctx, p_i32(toks, 2), p_i32(toks, 3)); reply_ok(); return true; }
    if cmd == "uniform2i" {
        webgl::uniform2i(ctx, p_i32(toks, 2), p_i32(toks, 3), p_i32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "uniform3i" {
        webgl::uniform3i(ctx, p_i32(toks, 2), p_i32(toks, 3), p_i32(toks, 4), p_i32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "uniform4i" {
        webgl::uniform4i(
            ctx,
            p_i32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "uniform1iv" {
        var v: i32[>..] = [];
        p_b64_i32s(toks, 3, v);
        webgl::uniform1iv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform2iv" {
        var v: i32[>..] = [];
        p_b64_i32s(toks, 3, v);
        webgl::uniform2iv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform3iv" {
        var v: i32[>..] = [];
        p_b64_i32s(toks, 3, v);
        webgl::uniform3iv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform4iv" {
        var v: i32[>..] = [];
        p_b64_i32s(toks, 3, v);
        webgl::uniform4iv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform1f" { webgl::uniform1f(ctx, p_i32(toks, 2), p_f32(toks, 3)); reply_ok(); return true; }
    if cmd == "uniform2f" {
        webgl::uniform2f(ctx, p_i32(toks, 2), p_f32(toks, 3), p_f32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "uniform3f" {
        webgl::uniform3f(ctx, p_i32(toks, 2), p_f32(toks, 3), p_f32(toks, 4), p_f32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "uniform4f" {
        webgl::uniform4f(
            ctx,
            p_i32(toks, 2),
            p_f32(toks, 3),
            p_f32(toks, 4),
            p_f32(toks, 5),
            p_f32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "uniform1fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::uniform1fv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform2fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::uniform2fv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform3fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::uniform3fv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform4fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 3, v);
        webgl::uniform4fv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform1ui" {
        webgl::uniform1ui(ctx, p_i32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "uniform2ui" {
        webgl::uniform2ui(ctx, p_i32(toks, 2), p_u32(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "uniform3ui" {
        webgl::uniform3ui(ctx, p_i32(toks, 2), p_u32(toks, 3), p_u32(toks, 4), p_u32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "uniform4ui" {
        webgl::uniform4ui(
            ctx,
            p_i32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
            p_u32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "uniform1uiv" {
        var v: u32[>..] = [];
        p_b64_u32s(toks, 3, v);
        webgl::uniform1uiv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform2uiv" {
        var v: u32[>..] = [];
        p_b64_u32s(toks, 3, v);
        webgl::uniform2uiv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform3uiv" {
        var v: u32[>..] = [];
        p_b64_u32s(toks, 3, v);
        webgl::uniform3uiv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform4uiv" {
        var v: u32[>..] = [];
        p_b64_u32s(toks, 3, v);
        webgl::uniform4uiv(ctx, p_i32(toks, 2), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix2fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix2fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix3fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix3fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix4fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix4fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix2x3fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix2x3fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix3x2fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix3x2fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix2x4fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix2x4fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix4x2fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix4x2fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix3x4fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix3x4fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "uniform_matrix4x3fv" {
        var v: f32[>..] = [];
        p_b64_f32s(toks, 4, v);
        webgl::uniform_matrix4x3fv(ctx, p_i32(toks, 2), p_bool(toks, 3), v[..]);
        reply_ok();
        return true;
    }
    if cmd == "get_uniform_indices" {
        // toks[2] = prog, toks[3] = b64 of NUL-separated names (or count + b64s)
        // Encoding: toks[3] = count, toks[4..] = base64 name_i
        let prog = p_u32(toks, 2);
        let count = p_i64(toks, 3);
        var buf:    u8[>..]  = [];
        var starts: i64[>..] = [];
        var lens:   i64[>..] = [];
        for i in count {
            let st = buf.len;
            if 4 + i < toks.len && toks[4 + i].len > 0 {
                let _ = base64::decode(buf, toks[4 + i]);
            }
            starts.push(st);
            lens.push(buf.len - st);
        }
        var names: (const u8[:])[>..] = [];
        for i in count {
            names.push(buf[starts[i]..starts[i] + lens[i]]);
        }
        var out_idx: u32[>..] = [];
        if count > 0 { out_idx.resize(count, 0); }
        let ok = webgl::get_uniform_indices(ctx, prog, names[..], out_idx[..]);
        reply_u32s_b64(ok, out_idx[..]);
        return true;
    }
    if cmd == "get_active_uniforms" {
        var indices: u32[>..] = [];
        p_b64_u32s(toks, 3, indices);
        var out_params: i32[>..] = [];
        if indices.len > 0 { out_params.resize(indices.len, 0); }
        let ok = webgl::get_active_uniforms(
            ctx,
            p_u32(toks, 2),
            indices[..],
            p_u32(toks, 4),
            out_params[..],
        );
        reply_i32s_b64(ok, out_params[..]);
        return true;
    }
    if cmd == "get_uniform_block_index" {
        var name: u8[>..] = [];
        p_b64_bytes(toks, 3, name);
        reply_u64(webgl::get_uniform_block_index(ctx, p_u32(toks, 2), name[..]));
        return true;
    }
    if cmd == "get_active_uniform_block_parameter" {
        let v = webgl::get_active_uniform_block_parameter(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
        );
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_active_uniform_block_indices" {
        let max_n = p_i64(toks, 4);
        var dst: u32[>..] = [];
        if max_n > 0 { dst.resize(max_n, 0); }
        let n = webgl::get_active_uniform_block_indices(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            dst[..],
        );
        if n < 0 {
            reply_u32s_b64(false, dst[0..0]);
        } else {
            reply_u32s_b64(true, dst[0..n]);
        }
        return true;
    }
    if cmd == "get_active_uniform_block_name" {
        var name: u8[>..] = [];
        let ok = webgl::get_active_uniform_block_name(ctx, p_u32(toks, 2), p_u32(toks, 3), name);
        reply_ok_flag_b64(ok, name[..]);
        return true;
    }
    if cmd == "uniform_block_binding" {
        webgl::uniform_block_binding(ctx, p_u32(toks, 2), p_u32(toks, 3), p_u32(toks, 4));
        reply_ok();
        return true;
    }
    return false;
}

fn handle_textures_samplers(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "create_texture" { reply_u64(webgl::create_texture(ctx)); return true; }
    if cmd == "delete_texture" {
        webgl::delete_texture(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_texture" { reply_bool(webgl::is_texture(ctx, p_u32(toks, 2))); return true; }
    if cmd == "active_texture" {
        webgl::active_texture(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "bind_texture" {
        webgl::bind_texture(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "tex_image_2d" {
        var px: u8[>..] = [];
        p_b64_bytes(toks, 10, px);
        webgl::tex_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            p_u32(toks, 9),
            px[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_sub_image_2d" {
        var px: u8[>..] = [];
        p_b64_bytes(toks, 10, px);
        webgl::tex_sub_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            p_u32(toks, 9),
            px[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_image_3d" {
        var px: u8[>..] = [];
        p_b64_bytes(toks, 11, px);
        webgl::tex_image_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_u32(toks, 9),
            p_u32(toks, 10),
            px[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_sub_image_3d" {
        var px: u8[>..] = [];
        p_b64_bytes(toks, 12, px);
        webgl::tex_sub_image_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u32(toks, 10),
            p_u32(toks, 11),
            px[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_image_2d_pbo" {
        webgl::tex_image_2d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            p_u32(toks, 9),
            p_u64(toks, 10),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_sub_image_2d_pbo" {
        webgl::tex_sub_image_2d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            p_u32(toks, 9),
            p_u64(toks, 10),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_image_3d_pbo" {
        webgl::tex_image_3d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_u32(toks, 9),
            p_u32(toks, 10),
            p_u64(toks, 11),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_sub_image_3d_pbo" {
        webgl::tex_sub_image_3d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u32(toks, 10),
            p_u32(toks, 11),
            p_u64(toks, 12),
        );
        reply_ok();
        return true;
    }
    if cmd == "copy_tex_image_2d" {
        webgl::copy_tex_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
        );
        reply_ok();
        return true;
    }
    if cmd == "copy_tex_sub_image_2d" {
        webgl::copy_tex_sub_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
        );
        reply_ok();
        return true;
    }
    if cmd == "copy_tex_sub_image_3d" {
        webgl::copy_tex_sub_image_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_i32(toks, 10),
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_image_2d" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 8, data);
        webgl::compressed_tex_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            data[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_sub_image_2d" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 9, data);
        webgl::compressed_tex_sub_image_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            data[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_image_3d" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 9, data);
        webgl::compressed_tex_image_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            data[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_sub_image_3d" {
        var data: u8[>..] = [];
        p_b64_bytes(toks, 11, data);
        webgl::compressed_tex_sub_image_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u32(toks, 10),
            data[..],
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_image_2d_pbo" {
        webgl::compressed_tex_image_2d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_u64(toks, 9),
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_sub_image_2d_pbo" {
        webgl::compressed_tex_sub_image_2d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_u32(toks, 8),
            p_i32(toks, 9),
            p_u64(toks, 10),
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_image_3d_pbo" {
        webgl::compressed_tex_image_3d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u64(toks, 10),
        );
        reply_ok();
        return true;
    }
    if cmd == "compressed_tex_sub_image_3d_pbo" {
        webgl::compressed_tex_sub_image_3d_pbo(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u32(toks, 10),
            p_i32(toks, 11),
            p_u64(toks, 12),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_storage_2d" {
        webgl::tex_storage_2d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_storage_3d" {
        webgl::tex_storage_3d(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
        );
        reply_ok();
        return true;
    }
    if cmd == "tex_parameteri" {
        webgl::tex_parameteri(ctx, p_u32(toks, 2), p_u32(toks, 3), p_i32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "tex_parameterf" {
        webgl::tex_parameterf(ctx, p_u32(toks, 2), p_u32(toks, 3), p_f32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "get_tex_parameter_i32" {
        let v = webgl::get_tex_parameter_i32(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_tex_parameter_f32" {
        let v = webgl::get_tex_parameter_f32(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_f32(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "generate_mipmap" {
        webgl::generate_mipmap(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "create_sampler" { reply_u64(webgl::create_sampler(ctx)); return true; }
    if cmd == "delete_sampler" {
        webgl::delete_sampler(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_sampler" { reply_bool(webgl::is_sampler(ctx, p_u32(toks, 2))); return true; }
    if cmd == "bind_sampler" {
        webgl::bind_sampler(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "sampler_parameteri" {
        webgl::sampler_parameteri(ctx, p_u32(toks, 2), p_u32(toks, 3), p_i32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "sampler_parameterf" {
        webgl::sampler_parameterf(ctx, p_u32(toks, 2), p_u32(toks, 3), p_f32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "get_sampler_parameter_i32" {
        let v = webgl::get_sampler_parameter_i32(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_sampler_parameter_f32" {
        let v = webgl::get_sampler_parameter_f32(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_f32(ctx.last_query_ok, v);
        return true;
    }
    return false;
}

fn handle_fbo_rbo_read_draw(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "create_framebuffer" { reply_u64(webgl::create_framebuffer(ctx)); return true; }
    if cmd == "delete_framebuffer" {
        webgl::delete_framebuffer(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_framebuffer" {
        reply_bool(webgl::is_framebuffer(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "bind_framebuffer" {
        webgl::bind_framebuffer(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "framebuffer_texture_2d" {
        webgl::framebuffer_texture_2d(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "framebuffer_texture_layer" {
        webgl::framebuffer_texture_layer(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "framebuffer_renderbuffer" {
        webgl::framebuffer_renderbuffer(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_u32(toks, 5),
        );
        reply_ok();
        return true;
    }
    if cmd == "check_framebuffer_status" {
        reply_u64(webgl::check_framebuffer_status(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "get_framebuffer_attachment_parameter" {
        let v = webgl::get_framebuffer_attachment_parameter(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
        );
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "create_renderbuffer" { reply_u64(webgl::create_renderbuffer(ctx)); return true; }
    if cmd == "delete_renderbuffer" {
        webgl::delete_renderbuffer(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_renderbuffer" {
        reply_bool(webgl::is_renderbuffer(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "bind_renderbuffer" {
        webgl::bind_renderbuffer(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "renderbuffer_storage" {
        webgl::renderbuffer_storage(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
        );
        reply_ok();
        return true;
    }
    if cmd == "renderbuffer_storage_multisample" {
        webgl::renderbuffer_storage_multisample(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "get_renderbuffer_parameter" {
        let v = webgl::get_renderbuffer_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_internalformat_parameter" {
        var dst: i32[16] = [0; 16];
        let n = webgl::get_internalformat_parameter(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            dst[..],
        );
        if !ctx.last_query_ok || n < 0 {
            reply_i32s_b64(false, dst[0..0]);
        } else {
            reply_i32s_b64(true, dst[0..n]);
        }
        return true;
    }
    if cmd == "blit_framebuffer" {
        webgl::blit_framebuffer(
            ctx,
            p_i32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
            p_i32(toks, 8),
            p_i32(toks, 9),
            p_u32(toks, 10),
            p_u32(toks, 11),
        );
        reply_ok();
        return true;
    }
    if cmd == "read_buffer" { webgl::read_buffer(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "draw_buffers" {
        var bufs: u32[>..] = [];
        p_b64_u32s(toks, 2, bufs);
        webgl::draw_buffers(ctx, bufs[..]);
        reply_ok();
        return true;
    }
    if cmd == "clear_bufferfv" {
        var vals: f32[>..] = [];
        p_b64_f32s(toks, 4, vals);
        webgl::clear_bufferfv(ctx, p_u32(toks, 2), p_i32(toks, 3), vals[..]);
        reply_ok();
        return true;
    }
    if cmd == "clear_bufferiv" {
        var vals: i32[>..] = [];
        p_b64_i32s(toks, 4, vals);
        webgl::clear_bufferiv(ctx, p_u32(toks, 2), p_i32(toks, 3), vals[..]);
        reply_ok();
        return true;
    }
    if cmd == "clear_bufferuiv" {
        var vals: u32[>..] = [];
        p_b64_u32s(toks, 4, vals);
        webgl::clear_bufferuiv(ctx, p_u32(toks, 2), p_i32(toks, 3), vals[..]);
        reply_ok();
        return true;
    }
    if cmd == "clear_bufferfi" {
        webgl::clear_bufferfi(ctx, p_u32(toks, 2), p_i32(toks, 3), p_f32(toks, 4), p_i32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "invalidate_framebuffer" {
        var atts: u32[>..] = [];
        p_b64_u32s(toks, 3, atts);
        webgl::invalidate_framebuffer(ctx, p_u32(toks, 2), atts[..]);
        reply_ok();
        return true;
    }
    if cmd == "invalidate_sub_framebuffer" {
        var atts: u32[>..] = [];
        p_b64_u32s(toks, 3, atts);
        webgl::invalidate_sub_framebuffer(
            ctx,
            p_u32(toks, 2),
            atts[..],
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_i32(toks, 6),
            p_i32(toks, 7),
        );
        reply_ok();
        return true;
    }
    if cmd == "read_pixels" {
        let byte_len = p_i64(toks, 8);
        var dst: u8[>..] = [];
        if toks.len > 9 && toks[9].len > 0 {
            p_b64_bytes(toks, 9, dst);
        }
        if byte_len > dst.len {
            dst.resize(byte_len, 0);
        } else if byte_len >= 0 && byte_len < dst.len {
            dst.resize(byte_len);
        }
        webgl::read_pixels(
            ctx,
            p_i32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_u32(toks, 6),
            p_u32(toks, 7),
            dst[..],
        );
        reply_b64(dst[..]);
        return true;
    }
    if cmd == "read_pixels_pbo" {
        webgl::read_pixels_pbo(
            ctx,
            p_i32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
            p_u32(toks, 6),
            p_u32(toks, 7),
            p_u64(toks, 8),
        );
        reply_ok();
        return true;
    }
    if cmd == "draw_arrays" {
        webgl::draw_arrays(ctx, p_u32(toks, 2), p_i32(toks, 3), p_i32(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "draw_elements" {
        webgl::draw_elements(ctx, p_u32(toks, 2), p_i32(toks, 3), p_u32(toks, 4), p_u64(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "draw_arrays_instanced" {
        webgl::draw_arrays_instanced(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_i32(toks, 4),
            p_i32(toks, 5),
        );
        reply_ok();
        return true;
    }
    if cmd == "draw_elements_instanced" {
        webgl::draw_elements_instanced(
            ctx,
            p_u32(toks, 2),
            p_i32(toks, 3),
            p_u32(toks, 4),
            p_u64(toks, 5),
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "draw_range_elements" {
        webgl::draw_range_elements(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            p_u32(toks, 4),
            p_i32(toks, 5),
            p_u32(toks, 6),
            p_u64(toks, 7),
        );
        reply_ok();
        return true;
    }
    return false;
}

fn handle_queries_sync_tfb_ext(
    ctx:  webgl::WebGlContext&,
    cmd:  const u8[:],
    toks: const (const u8[:])[:],
) -> bool {
    if cmd == "create_query" { reply_u64(webgl::create_query(ctx)); return true; }
    if cmd == "delete_query" { webgl::delete_query(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "is_query" { reply_bool(webgl::is_query(ctx, p_u32(toks, 2))); return true; }
    if cmd == "begin_query" {
        webgl::begin_query(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "end_query" { webgl::end_query(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "get_query" {
        reply_u64(webgl::get_query(ctx, p_u32(toks, 2), p_u32(toks, 3)));
        return true;
    }
    if cmd == "get_query_parameter" {
        let v = webgl::get_query_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_u64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "fence_sync" {
        reply_u64(webgl::fence_sync(ctx, p_u32(toks, 2), p_u32(toks, 3)));
        return true;
    }
    if cmd == "delete_sync" { webgl::delete_sync(ctx, p_u32(toks, 2)); reply_ok(); return true; }
    if cmd == "is_sync" { reply_bool(webgl::is_sync(ctx, p_u32(toks, 2))); return true; }
    if cmd == "client_wait_sync" {
        reply_u64(webgl::client_wait_sync(ctx, p_u32(toks, 2), p_u32(toks, 3), p_u64(toks, 4)));
        return true;
    }
    if cmd == "wait_sync" {
        webgl::wait_sync(ctx, p_u32(toks, 2), p_u32(toks, 3), p_u64(toks, 4));
        reply_ok();
        return true;
    }
    if cmd == "get_sync_parameter" {
        let v = webgl::get_sync_parameter(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_u64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "create_transform_feedback" {
        reply_u64(webgl::create_transform_feedback(ctx));
        return true;
    }
    if cmd == "delete_transform_feedback" {
        webgl::delete_transform_feedback(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "is_transform_feedback" {
        reply_bool(webgl::is_transform_feedback(ctx, p_u32(toks, 2)));
        return true;
    }
    if cmd == "bind_transform_feedback" {
        webgl::bind_transform_feedback(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "begin_transform_feedback" {
        webgl::begin_transform_feedback(ctx, p_u32(toks, 2));
        reply_ok();
        return true;
    }
    if cmd == "end_transform_feedback" {
        webgl::end_transform_feedback(ctx);
        reply_ok();
        return true;
    }
    if cmd == "pause_transform_feedback" {
        webgl::pause_transform_feedback(ctx);
        reply_ok();
        return true;
    }
    if cmd == "resume_transform_feedback" {
        webgl::resume_transform_feedback(ctx);
        reply_ok();
        return true;
    }
    if cmd == "transform_feedback_varyings" {
        // toks[2] = prog, toks[3] = buffer_mode, toks[4] = count, toks[5..] = b64 names
        let prog = p_u32(toks, 2);
        let mode = p_u32(toks, 3);
        let count = p_i64(toks, 4);
        var buf:    u8[>..]  = [];
        var starts: i64[>..] = [];
        var lens:   i64[>..] = [];
        for i in count {
            let st = buf.len;
            if 5 + i < toks.len && toks[5 + i].len > 0 {
                let _ = base64::decode(buf, toks[5 + i]);
            }
            starts.push(st);
            lens.push(buf.len - st);
        }
        var names: (const u8[:])[>..] = [];
        for i in count {
            names.push(buf[starts[i]..starts[i] + lens[i]]);
        }
        webgl::transform_feedback_varyings(ctx, prog, names[..], mode);
        reply_ok();
        return true;
    }
    if cmd == "get_transform_feedback_varying" {
        var sz:   i32     = 0;
        var ty:   u32     = 0;
        var name: u8[>..] = [];
        let ok = webgl::get_transform_feedback_varying(
            ctx,
            p_u32(toks, 2),
            p_u32(toks, 3),
            sz,
            ty,
            name,
        );
        var out: u8[>..] = [];
        out.append(if ok { "OK\t1\t" } else { "OK\t0\t" });
        format_int(out, sz, 10, 0, ' ');
        out.push('\t');
        format_uint(out, ty, 10, 0, ' ');
        out.push('\t');
        if name.len > 0 { base64::encode(out, name[..]); }
        send_line(out);
        return true;
    }
    if cmd == "get_parameter_i32" {
        let v = webgl::get_parameter_i32(ctx, p_u32(toks, 2));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_parameter_i64" {
        let v = webgl::get_parameter_i64(ctx, p_u32(toks, 2));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_parameter_f32" {
        let v = webgl::get_parameter_f32(ctx, p_u32(toks, 2));
        reply_opt_f32(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_parameter_bool" {
        let v = webgl::get_parameter_bool(ctx, p_u32(toks, 2));
        reply_opt_bool(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_parameter_str" {
        var s: u8[>..] = [];
        let ok = webgl::get_parameter_str(ctx, p_u32(toks, 2), s);
        reply_ok_flag_b64(ok, s[..]);
        return true;
    }
    if cmd == "get_parameter_iv" {
        var dst: i32[16] = [0; 16];
        let n = webgl::get_parameter_iv(ctx, p_u32(toks, 2), dst[..]);
        if !ctx.last_query_ok || n < 0 {
            reply_i32s_b64(false, dst[0..0]);
        } else {
            reply_i32s_b64(true, dst[0..n]);
        }
        return true;
    }
    if cmd == "get_parameter_fv" {
        var dst: f32[16] = [0.0; 16];
        let n = webgl::get_parameter_fv(ctx, p_u32(toks, 2), dst[..]);
        if !ctx.last_query_ok || n <= 0 {
            reply_f32s_b64(false, dst[0..0]);
        } else {
            reply_f32s_b64(true, dst[0..n]);
        }
        return true;
    }
    if cmd == "lose_context" { webgl::lose_context(ctx); reply_ok(); return true; }
    if cmd == "restore_context" { reply_bool(webgl::restore_context(ctx)); return true; }
    if cmd == "multi_draw_arrays_webgl" {
        var firsts: i32[>..] = [];
        var counts: i32[>..] = [];
        p_b64_i32s(toks, 3, firsts);
        p_b64_i32s(toks, 4, counts);
        webgl::multi_draw_arrays_webgl(ctx, p_u32(toks, 2), firsts[..], counts[..], p_i32(toks, 5));
        reply_ok();
        return true;
    }
    if cmd == "multi_draw_elements_webgl" {
        var counts:  i32[>..] = [];
        var offsets: u64[>..] = [];
        p_b64_i32s(toks, 3, counts);
        p_b64_u64s(toks, 5, offsets);
        webgl::multi_draw_elements_webgl(
            ctx,
            p_u32(toks, 2),
            counts[..],
            p_u32(toks, 4),
            offsets[..],
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "multi_draw_arrays_instanced_webgl" {
        var firsts:  i32[>..] = [];
        var counts:  i32[>..] = [];
        var icounts: i32[>..] = [];
        p_b64_i32s(toks, 3, firsts);
        p_b64_i32s(toks, 4, counts);
        p_b64_i32s(toks, 5, icounts);
        webgl::multi_draw_arrays_instanced_webgl(
            ctx,
            p_u32(toks, 2),
            firsts[..],
            counts[..],
            icounts[..],
            p_i32(toks, 6),
        );
        reply_ok();
        return true;
    }
    if cmd == "multi_draw_elements_instanced_webgl" {
        var counts:  i32[>..] = [];
        var offsets: u64[>..] = [];
        var icounts: i32[>..] = [];
        p_b64_i32s(toks, 3, counts);
        p_b64_u64s(toks, 5, offsets);
        p_b64_i32s(toks, 6, icounts);
        webgl::multi_draw_elements_instanced_webgl(
            ctx,
            p_u32(toks, 2),
            counts[..],
            p_u32(toks, 4),
            offsets[..],
            icounts[..],
            p_i32(toks, 7),
        );
        reply_ok();
        return true;
    }
    if cmd == "query_counter_ext" {
        webgl::query_counter_ext(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_ok();
        return true;
    }
    if cmd == "get_query_parameter_u64" {
        let v = webgl::get_query_parameter_u64(ctx, p_u32(toks, 2), p_u32(toks, 3));
        reply_opt_u64(ctx.last_query_ok, v);
        return true;
    }
    if cmd == "get_query_counter_bits_ext" {
        let v = webgl::get_query_counter_bits_ext(ctx, p_u32(toks, 2));
        reply_opt_i64(ctx.last_query_ok, v);
        return true;
    }
    return false;
}

fn dispatch_cmd(
    ctx:         webgl::WebGlContext&,
    slot_id:     i32,
    active_slot: i32&,
    cmd:         const u8[:],
    toks:        const (const u8[:])[:],
) {
    if cmd != "CREATE" && cmd != "DESTROY" && cmd != "MAKE_CURRENT" && cmd != "TICK_EPOCH" &&
        cmd != "RECORD_ERROR" && active_slot != slot_id && ctx.initialized && !ctx.context_lost {
        let _ = webgl::webgl_make_current(ctx);
        active_slot = slot_id;
    }
    if handle_lifecycle(ctx, cmd, toks) {
        if cmd == "CREATE" || cmd == "MAKE_CURRENT" {
            active_slot = slot_id;
        } else if cmd == "DESTROY" && active_slot == slot_id {
            active_slot = -1;
        }
        return;
    }
    if handle_pipeline(ctx, cmd, toks) { return; }
    if handle_buffers_and_vaos(ctx, cmd, toks) { return; }
    if handle_shaders_programs(ctx, cmd, toks) { return; }
    if handle_uniforms_and_ubos(ctx, cmd, toks) { return; }
    if handle_textures_samplers(ctx, cmd, toks) { return; }
    if handle_fbo_rbo_read_draw(ctx, cmd, toks) { return; }
    if handle_queries_sync_tfb_ext(ctx, cmd, toks) { return; }
    reply_err("unknown_cmd");
}

fn main() {
    var ctx0 = webgl::WebGlContext { .. };
    var ctx1 = webgl::WebGlContext { .. };
    var ctx2 = webgl::WebGlContext { .. };
    var ctx3 = webgl::WebGlContext { .. };
    var ctx4 = webgl::WebGlContext { .. };
    var ctx5 = webgl::WebGlContext { .. };
    var ctx6 = webgl::WebGlContext { .. };
    var ctx7 = webgl::WebGlContext { .. };
    var ctx8 = webgl::WebGlContext { .. };
    var ctx9 = webgl::WebGlContext { .. };
    var ctx10 = webgl::WebGlContext { .. };
    var ctx11 = webgl::WebGlContext { .. };
    var ctx12 = webgl::WebGlContext { .. };
    var ctx13 = webgl::WebGlContext { .. };
    var ctx14 = webgl::WebGlContext { .. };
    var ctx15 = webgl::WebGlContext { .. };
    var active_slot: i32     = -1;
    var line:        u8[>..] = [];

    loop {
        if line.len > 0 { line.clear(); }
        if !read_line(line) {
            break;
        }
        if line.len > 0 && line[line.len - 1] == '\r' {
            line.resize(line.len - 1);
        }
        if line.len == 0 {
            continue;
        }
        let toks = split(line[..], '\t');
        if toks.len == 0 {
            continue;
        }
        let first = toks[0];
        if first == "PING" {
            write_stdout("OK\tPONG\n");
            flush_stdout();
            continue;
        }
        if first == "QUIT" {
            reply_ok();
            break;
        }
        if toks.len < 2 {
            reply_err("missing_cmd");
            continue;
        }
        let slot_id = p_i32(toks, 0);
        let cmd = toks[1];
        if slot_id == 0 {
            dispatch_cmd(ctx0, 0, active_slot, cmd, toks[..]);
        } else if slot_id == 1 {
            dispatch_cmd(ctx1, 1, active_slot, cmd, toks[..]);
        } else if slot_id == 2 {
            dispatch_cmd(ctx2, 2, active_slot, cmd, toks[..]);
        } else if slot_id == 3 {
            dispatch_cmd(ctx3, 3, active_slot, cmd, toks[..]);
        } else if slot_id == 4 {
            dispatch_cmd(ctx4, 4, active_slot, cmd, toks[..]);
        } else if slot_id == 5 {
            dispatch_cmd(ctx5, 5, active_slot, cmd, toks[..]);
        } else if slot_id == 6 {
            dispatch_cmd(ctx6, 6, active_slot, cmd, toks[..]);
        } else if slot_id == 7 {
            dispatch_cmd(ctx7, 7, active_slot, cmd, toks[..]);
        } else if slot_id == 8 {
            dispatch_cmd(ctx8, 8, active_slot, cmd, toks[..]);
        } else if slot_id == 9 {
            dispatch_cmd(ctx9, 9, active_slot, cmd, toks[..]);
        } else if slot_id == 10 {
            dispatch_cmd(ctx10, 10, active_slot, cmd, toks[..]);
        } else if slot_id == 11 {
            dispatch_cmd(ctx11, 11, active_slot, cmd, toks[..]);
        } else if slot_id == 12 {
            dispatch_cmd(ctx12, 12, active_slot, cmd, toks[..]);
        } else if slot_id == 13 {
            dispatch_cmd(ctx13, 13, active_slot, cmd, toks[..]);
        } else if slot_id == 14 {
            dispatch_cmd(ctx14, 14, active_slot, cmd, toks[..]);
        } else if slot_id == 15 {
            dispatch_cmd(ctx15, 15, active_slot, cmd, toks[..]);
        } else {
            reply_err("bad_slot");
        }
    }

    if ctx0.initialized { webgl::webgl_destroy_context(ctx0); }
    if ctx1.initialized { webgl::webgl_destroy_context(ctx1); }
    if ctx2.initialized { webgl::webgl_destroy_context(ctx2); }
    if ctx3.initialized { webgl::webgl_destroy_context(ctx3); }
    if ctx4.initialized { webgl::webgl_destroy_context(ctx4); }
    if ctx5.initialized { webgl::webgl_destroy_context(ctx5); }
    if ctx6.initialized { webgl::webgl_destroy_context(ctx6); }
    if ctx7.initialized { webgl::webgl_destroy_context(ctx7); }
    if ctx8.initialized { webgl::webgl_destroy_context(ctx8); }
    if ctx9.initialized { webgl::webgl_destroy_context(ctx9); }
    if ctx10.initialized { webgl::webgl_destroy_context(ctx10); }
    if ctx11.initialized { webgl::webgl_destroy_context(ctx11); }
    if ctx12.initialized { webgl::webgl_destroy_context(ctx12); }
    if ctx13.initialized { webgl::webgl_destroy_context(ctx13); }
    if ctx14.initialized { webgl::webgl_destroy_context(ctx14); }
    if ctx15.initialized { webgl::webgl_destroy_context(ctx15); }
}
