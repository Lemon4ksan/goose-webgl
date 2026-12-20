#!/usr/bin/env node
// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan
//
// Real Khronos WebGL 1.0 & 2.0 Conformance Test Suite (CTS) runner for goose-webgl.
//
// Automatically:
//   1. Sparse-clones https://github.com/KhronosGroup/WebGL.git into vendor/webgl-cts/ if absent.
//   2. Builds tools/cts/webgl_cts_host.goose into bin/webgl_cts_host(.exe) if missing/stale.
//   3. Executes unmodified Khronos .html CTS tests in isolated vm contexts against
//      the persistent Goose host (live ANGLE GPU via vendor/angle, or --software).
//
// Usage:
//   node|bun tools/cts/run_khronos_cts.mjs [options] [filter]
//   Options:
//     --webgl1          Run only WebGL 1.0 (conformance/*) tests
//     --webgl2          Run only WebGL 2.0 (conformance2/*) tests
//     --all             Run all discovered .html tests in vendor/webgl-cts/sdk/tests/
//     --filter <str>    Filter test paths by substring (also searches full CTS tree)
//     --verbose, -v     Print failure details for failing tests
//     --software        Use SoftwareNull backend instead of live ANGLE
//     --fail-on-skip    Exit non-zero if any sub-check or test file is skipped
//     --timeout <ms>    Per-test async drain timeout (default: 300000)

import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { types } from 'node:util';
import { execFileSync } from 'node:child_process';
import { Worker } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..');
const CTS_REPO_DIR = path.join(REPO_ROOT, 'vendor', 'webgl-cts');
const CTS_TESTS_DIR = path.join(CTS_REPO_DIR, 'sdk', 'tests');
const MANIFEST_PATH = path.join(__dirname, 'cts_suite_list.json');
const HOST_SRC = path.join(__dirname, 'webgl_cts_host.goose');
const IS_WIN = process.platform === 'win32';
const HOST_BIN = path.join(REPO_ROOT, 'bin', IS_WIN ? 'webgl_cts_host.exe' : 'webgl_cts_host');
const ANGLE_LIB_DIR = path.join(REPO_ROOT, 'vendor', 'angle');

// ---- WebGL 1.0 & 2.0 Standard Constants ------------------------------------

const WEBGL1_CONSTANTS = {
  DEPTH_BUFFER_BIT: 0x00000100,
  STENCIL_BUFFER_BIT: 0x00000400,
  COLOR_BUFFER_BIT: 0x00004000,
  POINTS: 0x0000,
  LINES: 0x0001,
  LINE_LOOP: 0x0002,
  LINE_STRIP: 0x0003,
  TRIANGLES: 0x0004,
  TRIANGLE_STRIP: 0x0005,
  TRIANGLE_FAN: 0x0006,
  ZERO: 0,
  ONE: 1,
  SRC_COLOR: 0x0300,
  ONE_MINUS_SRC_COLOR: 0x0301,
  SRC_ALPHA: 0x0302,
  ONE_MINUS_SRC_ALPHA: 0x0303,
  DST_ALPHA: 0x0304,
  ONE_MINUS_DST_ALPHA: 0x0305,
  DST_COLOR: 0x0306,
  ONE_MINUS_DST_COLOR: 0x0307,
  SRC_ALPHA_SATURATE: 0x0308,
  FUNC_ADD: 0x8006,
  BLEND_EQUATION: 0x8009,
  BLEND_EQUATION_RGB: 0x8009,
  BLEND_EQUATION_ALPHA: 0x883D,
  FUNC_SUBTRACT: 0x800A,
  FUNC_REVERSE_SUBTRACT: 0x800B,
  BLEND_DST_RGB: 0x80C8,
  BLEND_SRC_RGB: 0x80C9,
  BLEND_DST_ALPHA: 0x80CA,
  BLEND_SRC_ALPHA: 0x80CB,
  CONSTANT_COLOR: 0x8001,
  ONE_MINUS_CONSTANT_COLOR: 0x8002,
  CONSTANT_ALPHA: 0x8003,
  ONE_MINUS_CONSTANT_ALPHA: 0x8004,
  BLEND_COLOR: 0x8005,
  ARRAY_BUFFER: 0x8892,
  ELEMENT_ARRAY_BUFFER: 0x8893,
  ARRAY_BUFFER_BINDING: 0x8894,
  ELEMENT_ARRAY_BUFFER_BINDING: 0x8895,
  STREAM_DRAW: 0x88E0,
  STATIC_DRAW: 0x88E4,
  DYNAMIC_DRAW: 0x88E8,
  BUFFER_SIZE: 0x8764,
  BUFFER_USAGE: 0x8765,
  CURRENT_VERTEX_ATTRIB: 0x8626,
  FRONT: 0x0404,
  BACK: 0x0405,
  FRONT_AND_BACK: 0x0408,
  CULL_FACE: 0x0B44,
  BLEND: 0x0BE2,
  DITHER: 0x0BD0,
  STENCIL_TEST: 0x0B90,
  DEPTH_TEST: 0x0B71,
  SCISSOR_TEST: 0x0C11,
  POLYGON_OFFSET_FILL: 0x8037,
  SAMPLE_ALPHA_TO_COVERAGE: 0x809E,
  SAMPLE_COVERAGE: 0x80A0,
  NO_ERROR: 0,
  INVALID_ENUM: 0x0500,
  INVALID_VALUE: 0x0501,
  INVALID_OPERATION: 0x0502,
  OUT_OF_MEMORY: 0x0505,
  CW: 0x0900,
  CCW: 0x0901,
  LINE_WIDTH: 0x0B21,
  ALIASED_POINT_SIZE_RANGE: 0x846D,
  ALIASED_LINE_WIDTH_RANGE: 0x846E,
  CULL_FACE_MODE: 0x0B45,
  FRONT_FACE: 0x0B46,
  DEPTH_RANGE: 0x0B70,
  DEPTH_WRITEMASK: 0x0B72,
  DEPTH_CLEAR_VALUE: 0x0B73,
  DEPTH_FUNC: 0x0B74,
  STENCIL_CLEAR_VALUE: 0x0B91,
  STENCIL_FUNC: 0x0B92,
  STENCIL_FAIL: 0x0B94,
  STENCIL_PASS_DEPTH_FAIL: 0x0B95,
  STENCIL_PASS_DEPTH_PASS: 0x0B96,
  STENCIL_REF: 0x0B97,
  STENCIL_VALUE_MASK: 0x0B93,
  STENCIL_WRITEMASK: 0x0B98,
  STENCIL_BACK_FUNC: 0x8800,
  STENCIL_BACK_FAIL: 0x8801,
  STENCIL_BACK_PASS_DEPTH_FAIL: 0x8802,
  STENCIL_BACK_PASS_DEPTH_PASS: 0x8803,
  STENCIL_BACK_REF: 0x8CA3,
  STENCIL_BACK_VALUE_MASK: 0x8CA4,
  STENCIL_BACK_WRITEMASK: 0x8CA5,
  VIEWPORT: 0x0BA2,
  SCISSOR_BOX: 0x0C10,
  COLOR_CLEAR_VALUE: 0x0C22,
  COLOR_WRITEMASK: 0x0C23,
  UNPACK_ALIGNMENT: 0x0CF5,
  PACK_ALIGNMENT: 0x0D05,
  MAX_TEXTURE_SIZE: 0x0D33,
  MAX_VIEWPORT_DIMS: 0x0D3A,
  SUBPIXEL_BITS: 0x0D50,
  RED_BITS: 0x0D52,
  GREEN_BITS: 0x0D53,
  BLUE_BITS: 0x0D54,
  ALPHA_BITS: 0x0D55,
  DEPTH_BITS: 0x0D56,
  STENCIL_BITS: 0x0D57,
  POLYGON_OFFSET_UNITS: 0x2A00,
  POLYGON_OFFSET_FACTOR: 0x8038,
  TEXTURE_BINDING_2D: 0x8069,
  SAMPLE_BUFFERS: 0x80A8,
  SAMPLES: 0x80A9,
  SAMPLE_COVERAGE_VALUE: 0x80AA,
  SAMPLE_COVERAGE_INVERT: 0x80AB,
  COMPRESSED_TEXTURE_FORMATS: 0x86A3,
  DONT_CARE: 0x1100,
  FASTEST: 0x1101,
  NICEST: 0x1102,
  GENERATE_MIPMAP_HINT: 0x8192,
  BYTE: 0x1400,
  UNSIGNED_BYTE: 0x1401,
  SHORT: 0x1402,
  UNSIGNED_SHORT: 0x1403,
  INT: 0x1404,
  UNSIGNED_INT: 0x1405,
  FLOAT: 0x1406,
  DEPTH_COMPONENT: 0x1902,
  ALPHA: 0x1906,
  RGB: 0x1907,
  RGBA: 0x1908,
  LUMINANCE: 0x1909,
  LUMINANCE_ALPHA: 0x190A,
  UNSIGNED_SHORT_4_4_4_4: 0x8033,
  UNSIGNED_SHORT_5_5_5_1: 0x8034,
  UNSIGNED_SHORT_5_6_5: 0x8363,
  FRAGMENT_SHADER: 0x8B30,
  VERTEX_SHADER: 0x8B31,
  MAX_VERTEX_ATTRIBS: 0x8869,
  MAX_VERTEX_UNIFORM_VECTORS: 0x8DFB,
  MAX_VARYING_VECTORS: 0x8DFC,
  MAX_COMBINED_TEXTURE_IMAGE_UNITS: 0x8B4D,
  MAX_VERTEX_TEXTURE_IMAGE_UNITS: 0x8B4C,
  MAX_TEXTURE_IMAGE_UNITS: 0x8872,
  MAX_FRAGMENT_UNIFORM_VECTORS: 0x8DFD,
  SHADER_TYPE: 0x8B4F,
  DELETE_STATUS: 0x8B80,
  LINK_STATUS: 0x8B82,
  VALIDATE_STATUS: 0x8B83,
  ATTACHED_SHADERS: 0x8B85,
  ACTIVE_UNIFORMS: 0x8B86,
  ACTIVE_ATTRIBUTES: 0x8B89,
  SHADING_LANGUAGE_VERSION: 0x8B8C,
  CURRENT_PROGRAM: 0x8B8D,
  NEVER: 0x0200,
  LESS: 0x0201,
  EQUAL: 0x0202,
  LEQUAL: 0x0203,
  GREATER: 0x0204,
  NOTEQUAL: 0x0205,
  GEQUAL: 0x0206,
  ALWAYS: 0x0207,
  KEEP: 0x1E00,
  REPLACE: 0x1E01,
  INCR: 0x1E02,
  DECR: 0x1E03,
  INVERT: 0x150A,
  INCR_WRAP: 0x8507,
  DECR_WRAP: 0x8508,
  VENDOR: 0x1F00,
  RENDERER: 0x1F01,
  VERSION: 0x1F02,
  NEAREST: 0x2600,
  LINEAR: 0x2601,
  NEAREST_MIPMAP_NEAREST: 0x2700,
  LINEAR_MIPMAP_NEAREST: 0x2701,
  NEAREST_MIPMAP_LINEAR: 0x2702,
  LINEAR_MIPMAP_LINEAR: 0x2703,
  TEXTURE_MAG_FILTER: 0x2800,
  TEXTURE_MIN_FILTER: 0x2801,
  TEXTURE_WRAP_S: 0x2802,
  TEXTURE_WRAP_T: 0x2803,
  TEXTURE_2D: 0x0DE1,
  TEXTURE: 0x1702,
  TEXTURE_CUBE_MAP: 0x8513,
  TEXTURE_BINDING_CUBE_MAP: 0x8514,
  TEXTURE_CUBE_MAP_POSITIVE_X: 0x8515,
  TEXTURE_CUBE_MAP_NEGATIVE_X: 0x8516,
  TEXTURE_CUBE_MAP_POSITIVE_Y: 0x8517,
  TEXTURE_CUBE_MAP_NEGATIVE_Y: 0x8518,
  TEXTURE_CUBE_MAP_POSITIVE_Z: 0x8519,
  TEXTURE_CUBE_MAP_NEGATIVE_Z: 0x851A,
  MAX_CUBE_MAP_TEXTURE_SIZE: 0x851C,
  TEXTURE0: 0x84C0, TEXTURE1: 0x84C1, TEXTURE2: 0x84C2, TEXTURE3: 0x84C3,
  TEXTURE4: 0x84C4, TEXTURE5: 0x84C5, TEXTURE6: 0x84C6, TEXTURE7: 0x84C7,
  TEXTURE8: 0x84C8, TEXTURE9: 0x84C9, TEXTURE10: 0x84CA, TEXTURE11: 0x84CB,
  TEXTURE12: 0x84CC, TEXTURE13: 0x84CD, TEXTURE14: 0x84CE, TEXTURE15: 0x84CF,
  TEXTURE16: 0x84D0, TEXTURE17: 0x84D1, TEXTURE18: 0x84D2, TEXTURE19: 0x84D3,
  TEXTURE20: 0x84D4, TEXTURE21: 0x84D5, TEXTURE22: 0x84D6, TEXTURE23: 0x84D7,
  TEXTURE24: 0x84D8, TEXTURE25: 0x84D9, TEXTURE26: 0x84DA, TEXTURE27: 0x84DB,
  TEXTURE28: 0x84DC, TEXTURE29: 0x84DD, TEXTURE30: 0x84DE, TEXTURE31: 0x84DF,
  ACTIVE_TEXTURE: 0x84E0,
  REPEAT: 0x2901,
  CLAMP_TO_EDGE: 0x812F,
  MIRRORED_REPEAT: 0x8370,
  FLOAT_VEC2: 0x8B50,
  FLOAT_VEC3: 0x8B51,
  FLOAT_VEC4: 0x8B52,
  INT_VEC2: 0x8B53,
  INT_VEC3: 0x8B54,
  INT_VEC4: 0x8B55,
  BOOL: 0x8B56,
  BOOL_VEC2: 0x8B57,
  BOOL_VEC3: 0x8B58,
  BOOL_VEC4: 0x8B59,
  FLOAT_MAT2: 0x8B5A,
  FLOAT_MAT3: 0x8B5B,
  FLOAT_MAT4: 0x8B5C,
  SAMPLER_2D: 0x8B5E,
  SAMPLER_CUBE: 0x8B60,
  VERTEX_ATTRIB_ARRAY_ENABLED: 0x8622,
  VERTEX_ATTRIB_ARRAY_SIZE: 0x8623,
  VERTEX_ATTRIB_ARRAY_STRIDE: 0x8624,
  VERTEX_ATTRIB_ARRAY_TYPE: 0x8625,
  VERTEX_ATTRIB_ARRAY_NORMALIZED: 0x886A,
  VERTEX_ATTRIB_ARRAY_POINTER: 0x8645,
  VERTEX_ATTRIB_ARRAY_BUFFER_BINDING: 0x889F,
  IMPLEMENTATION_COLOR_READ_TYPE: 0x8B9A,
  IMPLEMENTATION_COLOR_READ_FORMAT: 0x8B9B,
  COMPILE_STATUS: 0x8B81,
  LOW_FLOAT: 0x8DF0,
  MEDIUM_FLOAT: 0x8DF1,
  HIGH_FLOAT: 0x8DF2,
  LOW_INT: 0x8DF3,
  MEDIUM_INT: 0x8DF4,
  HIGH_INT: 0x8DF5,
  FRAMEBUFFER: 0x8D40,
  RENDERBUFFER: 0x8D41,
  RGBA4: 0x8056,
  RGB5_A1: 0x8057,
  RGB565: 0x8D62,
  DEPTH_COMPONENT16: 0x81A5,
  STENCIL_INDEX8: 0x8D48,
  DEPTH_STENCIL: 0x84F9,
  RENDERBUFFER_WIDTH: 0x8D42,
  RENDERBUFFER_HEIGHT: 0x8D43,
  RENDERBUFFER_INTERNAL_FORMAT: 0x8D44,
  RENDERBUFFER_RED_SIZE: 0x8D50,
  RENDERBUFFER_GREEN_SIZE: 0x8D51,
  RENDERBUFFER_BLUE_SIZE: 0x8D52,
  RENDERBUFFER_ALPHA_SIZE: 0x8D53,
  RENDERBUFFER_DEPTH_SIZE: 0x8D54,
  RENDERBUFFER_STENCIL_SIZE: 0x8D55,
  FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE: 0x8CD0,
  FRAMEBUFFER_ATTACHMENT_OBJECT_NAME: 0x8CD1,
  FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL: 0x8CD2,
  FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE: 0x8CD3,
  COLOR_ATTACHMENT0: 0x8CE0,
  DEPTH_ATTACHMENT: 0x8D00,
  STENCIL_ATTACHMENT: 0x8D20,
  DEPTH_STENCIL_ATTACHMENT: 0x821A,
  NONE: 0,
  FRAMEBUFFER_COMPLETE: 0x8CD5,
  FRAMEBUFFER_INCOMPLETE_ATTACHMENT: 0x8CD6,
  FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT: 0x8CD7,
  FRAMEBUFFER_INCOMPLETE_DIMENSIONS: 0x8CD9,
  FRAMEBUFFER_UNSUPPORTED: 0x8CDD,
  FRAMEBUFFER_BINDING: 0x8CA6,
  RENDERBUFFER_BINDING: 0x8CA7,
  MAX_RENDERBUFFER_SIZE: 0x84E8,
  INVALID_FRAMEBUFFER_OPERATION: 0x0506,
  UNPACK_FLIP_Y_WEBGL: 0x9240,
  UNPACK_PREMULTIPLY_ALPHA_WEBGL: 0x9241,
  CONTEXT_LOST_WEBGL: 0x9242,
  UNPACK_COLORSPACE_CONVERSION_WEBGL: 0x9243,
  BROWSER_DEFAULT_WEBGL: 0x9244,
};

const WEBGL2_CONSTANTS = {
  ...WEBGL1_CONSTANTS,
  READ_BUFFER: 0x0C02,
  UNPACK_ROW_LENGTH: 0x0CF2,
  UNPACK_SKIP_ROWS: 0x0CF3,
  UNPACK_SKIP_PIXELS: 0x0CF4,
  PACK_ROW_LENGTH: 0x0D02,
  PACK_SKIP_ROWS: 0x0D03,
  PACK_SKIP_PIXELS: 0x0D04,
  COLOR: 0x1800,
  DEPTH: 0x1801,
  STENCIL: 0x1802,
  RED: 0x1903,
  RGB8: 0x8051,
  RGBA8: 0x8058,
  RGB10_A2: 0x8059,
  TEXTURE_BINDING_3D: 0x806A,
  UNPACK_SKIP_IMAGES: 0x806D,
  UNPACK_IMAGE_HEIGHT: 0x806E,
  TEXTURE_3D: 0x806F,
  TEXTURE_WRAP_R: 0x8072,
  MAX_3D_TEXTURE_SIZE: 0x8073,
  UNSIGNED_INT_2_10_10_10_REV: 0x8368,
  MAX_ELEMENTS_VERTICES: 0x80E8,
  MAX_ELEMENTS_INDICES: 0x80E9,
  TEXTURE_MIN_LOD: 0x813A,
  TEXTURE_MAX_LOD: 0x813B,
  TEXTURE_BASE_LEVEL: 0x813C,
  TEXTURE_MAX_LEVEL: 0x813D,
  MIN: 0x8007,
  MAX: 0x8008,
  DEPTH_COMPONENT24: 0x81A6,
  MAX_TEXTURE_LOD_BIAS: 0x84FD,
  TEXTURE_COMPARE_MODE: 0x884C,
  TEXTURE_COMPARE_FUNC: 0x884D,
  CURRENT_QUERY: 0x8865,
  QUERY_RESULT: 0x8866,
  QUERY_RESULT_AVAILABLE: 0x8867,
  STREAM_READ: 0x88E1,
  STREAM_COPY: 0x88E2,
  STATIC_READ: 0x88E5,
  STATIC_COPY: 0x88E6,
  DYNAMIC_READ: 0x88E9,
  DYNAMIC_COPY: 0x88EA,
  MAX_DRAW_BUFFERS: 0x8824,
  DRAW_BUFFER0: 0x8825, DRAW_BUFFER1: 0x8826, DRAW_BUFFER2: 0x8827, DRAW_BUFFER3: 0x8828,
  DRAW_BUFFER4: 0x8829, DRAW_BUFFER5: 0x882A, DRAW_BUFFER6: 0x882B, DRAW_BUFFER7: 0x882C,
  DRAW_BUFFER8: 0x882D, DRAW_BUFFER9: 0x882E, DRAW_BUFFER10: 0x882F, DRAW_BUFFER11: 0x8830,
  DRAW_BUFFER12: 0x8831, DRAW_BUFFER13: 0x8832, DRAW_BUFFER14: 0x8833, DRAW_BUFFER15: 0x8834,
  MAX_FRAGMENT_UNIFORM_COMPONENTS: 0x8B49,
  MAX_VERTEX_UNIFORM_COMPONENTS: 0x8B4A,
  SAMPLER_3D: 0x8B5F,
  SAMPLER_2D_SHADOW: 0x8B62,
  FRAGMENT_SHADER_DERIVATIVE_HINT: 0x8B8B,
  PIXEL_PACK_BUFFER: 0x88EB,
  PIXEL_UNPACK_BUFFER: 0x88EC,
  PIXEL_PACK_BUFFER_BINDING: 0x88ED,
  PIXEL_UNPACK_BUFFER_BINDING: 0x88EF,
  FLOAT_MAT2x3: 0x8B65,
  FLOAT_MAT2x4: 0x8B66,
  FLOAT_MAT3x2: 0x8B67,
  FLOAT_MAT3x4: 0x8B68,
  FLOAT_MAT4x2: 0x8B69,
  FLOAT_MAT4x3: 0x8B6A,
  SRGB: 0x8C40,
  SRGB8: 0x8C41,
  SRGB8_ALPHA8: 0x8C43,
  COMPARE_REF_TO_TEXTURE: 0x884E,
  RGBA32F: 0x8814,
  RGB32F: 0x8815,
  RGBA16F: 0x881A,
  RGB16F: 0x881B,
  VERTEX_ATTRIB_ARRAY_INTEGER: 0x88FD,
  MAX_ARRAY_TEXTURE_LAYERS: 0x88FF,
  MIN_PROGRAM_TEXEL_OFFSET: 0x8904,
  MAX_PROGRAM_TEXEL_OFFSET: 0x8905,
  MAX_VARYING_COMPONENTS: 0x8B4B,
  TEXTURE_2D_ARRAY: 0x8C1A,
  TEXTURE_BINDING_2D_ARRAY: 0x8C1D,
  R11F_G11F_B10F: 0x8C3A,
  UNSIGNED_INT_10F_11F_11F_REV: 0x8C3B,
  RGB9_E5: 0x8C3D,
  UNSIGNED_INT_5_9_9_9_REV: 0x8C3E,
  TRANSFORM_FEEDBACK_BUFFER_MODE: 0x8C7F,
  MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS: 0x8C80,
  TRANSFORM_FEEDBACK_VARYINGS: 0x8C83,
  TRANSFORM_FEEDBACK_BUFFER_START: 0x8C84,
  TRANSFORM_FEEDBACK_BUFFER_SIZE: 0x8C85,
  TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN: 0x8C88,
  RASTERIZER_DISCARD: 0x8C89,
  MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS: 0x8C8A,
  MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS: 0x8C8B,
  INTERLEAVED_ATTRIBS: 0x8C8C,
  SEPARATE_ATTRIBS: 0x8C8D,
  TRANSFORM_FEEDBACK_BUFFER: 0x8C8E,
  TRANSFORM_FEEDBACK_BUFFER_BINDING: 0x8C8F,
  RGBA32UI: 0x8D70,
  RGB32UI: 0x8D71,
  RGBA16UI: 0x8D76,
  RGB16UI: 0x8D77,
  RGBA8UI: 0x8D7C,
  RGB8UI: 0x8D7D,
  RGBA32I: 0x8D82,
  RGB32I: 0x8D83,
  RGBA16I: 0x8D88,
  RGB16I: 0x8D89,
  RGBA8I: 0x8D8E,
  RGB8I: 0x8D8F,
  RED_INTEGER: 0x8D94,
  RGB_INTEGER: 0x8D98,
  RGBA_INTEGER: 0x8D99,
  SAMPLER_2D_ARRAY: 0x8DC1,
  SAMPLER_2D_ARRAY_SHADOW: 0x8DC4,
  SAMPLER_CUBE_SHADOW: 0x8DC5,
  UNSIGNED_INT_VEC2: 0x8DC6,
  UNSIGNED_INT_VEC3: 0x8DC7,
  UNSIGNED_INT_VEC4: 0x8DC8,
  INT_SAMPLER_2D: 0x8DCA,
  INT_SAMPLER_3D: 0x8DCB,
  INT_SAMPLER_CUBE: 0x8DCC,
  INT_SAMPLER_2D_ARRAY: 0x8DCF,
  UNSIGNED_INT_SAMPLER_2D: 0x8DD2,
  UNSIGNED_INT_SAMPLER_3D: 0x8DD3,
  UNSIGNED_INT_SAMPLER_CUBE: 0x8DD4,
  UNSIGNED_INT_SAMPLER_2D_ARRAY: 0x8DD7,
  DEPTH_COMPONENT32F: 0x8CAC,
  DEPTH32F_STENCIL8: 0x8CAD,
  FLOAT_32_UNSIGNED_INT_24_8_REV: 0x8DAD,
  FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING: 0x8210,
  FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE: 0x8211,
  FRAMEBUFFER_ATTACHMENT_RED_SIZE: 0x8212,
  FRAMEBUFFER_ATTACHMENT_GREEN_SIZE: 0x8213,
  FRAMEBUFFER_ATTACHMENT_BLUE_SIZE: 0x8214,
  FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE: 0x8215,
  FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE: 0x8216,
  FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE: 0x8217,
  FRAMEBUFFER_DEFAULT: 0x8218,
  UNSIGNED_INT_24_8: 0x84FA,
  DEPTH24_STENCIL8: 0x88F0,
  UNSIGNED_NORMALIZED: 0x8C17,
  DRAW_FRAMEBUFFER_BINDING: 0x8CA6,
  READ_FRAMEBUFFER: 0x8CA8,
  DRAW_FRAMEBUFFER: 0x8CA9,
  READ_FRAMEBUFFER_BINDING: 0x8CAA,
  RENDERBUFFER_SAMPLES: 0x8CAB,
  FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER: 0x8CD4,
  MAX_COLOR_ATTACHMENTS: 0x8CDF,
  COLOR_ATTACHMENT1: 0x8CE1, COLOR_ATTACHMENT2: 0x8CE2, COLOR_ATTACHMENT3: 0x8CE3,
  COLOR_ATTACHMENT4: 0x8CE4, COLOR_ATTACHMENT5: 0x8CE5, COLOR_ATTACHMENT6: 0x8CE6,
  COLOR_ATTACHMENT7: 0x8CE7, COLOR_ATTACHMENT8: 0x8CE8, COLOR_ATTACHMENT9: 0x8CE9,
  COLOR_ATTACHMENT10: 0x8CEA, COLOR_ATTACHMENT11: 0x8CEB, COLOR_ATTACHMENT12: 0x8CEC,
  COLOR_ATTACHMENT13: 0x8CED, COLOR_ATTACHMENT14: 0x8CEE, COLOR_ATTACHMENT15: 0x8CEF,
  FRAMEBUFFER_INCOMPLETE_MULTISAMPLE: 0x8D56,
  MAX_SAMPLES: 0x8D57,
  HALF_FLOAT: 0x140B,
  RG: 0x8227,
  RG_INTEGER: 0x8228,
  R8: 0x8229,
  RG8: 0x822B,
  R16F: 0x822D,
  R32F: 0x822E,
  RG16F: 0x822F,
  RG32F: 0x8230,
  R8I: 0x8231,
  R8UI: 0x8232,
  R16I: 0x8233,
  R16UI: 0x8234,
  R32I: 0x8235,
  R32UI: 0x8236,
  RG8I: 0x8237,
  RG8UI: 0x8238,
  RG16I: 0x8239,
  RG16UI: 0x823A,
  RG32I: 0x823B,
  RG32UI: 0x823C,
  VERTEX_ARRAY_BINDING: 0x85B5,
  R8_SNORM: 0x8F94,
  RG8_SNORM: 0x8F95,
  RGB8_SNORM: 0x8F96,
  RGBA8_SNORM: 0x8F97,
  SIGNED_NORMALIZED: 0x8F9C,
  COPY_READ_BUFFER: 0x8F36,
  COPY_WRITE_BUFFER: 0x8F37,
  COPY_READ_BUFFER_BINDING: 0x8F36,
  COPY_WRITE_BUFFER_BINDING: 0x8F37,
  UNIFORM_BUFFER: 0x8A11,
  UNIFORM_BUFFER_BINDING: 0x8A28,
  UNIFORM_BUFFER_START: 0x8A29,
  UNIFORM_BUFFER_SIZE: 0x8A2A,
  MAX_VERTEX_UNIFORM_BLOCKS: 0x8A2B,
  MAX_FRAGMENT_UNIFORM_BLOCKS: 0x8A2D,
  MAX_COMBINED_UNIFORM_BLOCKS: 0x8A2E,
  MAX_UNIFORM_BUFFER_BINDINGS: 0x8A2F,
  MAX_UNIFORM_BLOCK_SIZE: 0x8A30,
  MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS: 0x8A31,
  MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS: 0x8A33,
  UNIFORM_BUFFER_OFFSET_ALIGNMENT: 0x8A34,
  ACTIVE_UNIFORM_BLOCKS: 0x8A36,
  UNIFORM_TYPE: 0x8A37,
  UNIFORM_SIZE: 0x8A38,
  UNIFORM_BLOCK_INDEX: 0x8A3A,
  UNIFORM_OFFSET: 0x8A3B,
  UNIFORM_ARRAY_STRIDE: 0x8A3C,
  UNIFORM_MATRIX_STRIDE: 0x8A3D,
  UNIFORM_IS_ROW_MAJOR: 0x8A3E,
  UNIFORM_BLOCK_BINDING: 0x8A3F,
  UNIFORM_BLOCK_DATA_SIZE: 0x8A40,
  UNIFORM_BLOCK_ACTIVE_UNIFORMS: 0x8A42,
  UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES: 0x8A43,
  UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER: 0x8A44,
  UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER: 0x8A46,
  OBJECT_TYPE: 0x9112,
  SYNC_CONDITION: 0x9113,
  SYNC_STATUS: 0x9114,
  SYNC_FLAGS: 0x9115,
  SYNC_FENCE: 0x9116,
  SYNC_GPU_COMMANDS_COMPLETE: 0x9117,
  UNSIGNALED: 0x9118,
  SIGNALED: 0x9119,
  ALREADY_SIGNALED: 0x911A,
  TIMEOUT_EXPIRED: 0x911B,
  CONDITION_SATISFIED: 0x911C,
  WAIT_FAILED: 0x911D,
  SYNC_FLUSH_COMMANDS_BIT: 0x00000001,
  VERTEX_ATTRIB_ARRAY_DIVISOR: 0x88FE,
  ANY_SAMPLES_PASSED: 0x8C2F,
  ANY_SAMPLES_PASSED_CONSERVATIVE: 0x8D6A,
  SAMPLER_BINDING: 0x8919,
  RGB10_A2UI: 0x906F,
  INT_2_10_10_10_REV: 0x8D9F,
  TRANSFORM_FEEDBACK: 0x8E22,
  TRANSFORM_FEEDBACK_PAUSED: 0x8E23,
  TRANSFORM_FEEDBACK_ACTIVE: 0x8E24,
  TRANSFORM_FEEDBACK_BINDING: 0x8E25,
  TEXTURE_IMMUTABLE_FORMAT: 0x912F,
  MAX_ELEMENT_INDEX: 0x8D6B,
  TEXTURE_IMMUTABLE_LEVELS: 0x82DF,
  INVALID_INDEX: 0xFFFFFFFF,
  MAX_SERVER_WAIT_TIMEOUT: 0x9111,
  MAX_VERTEX_OUTPUT_COMPONENTS: 0x9122,
  MAX_FRAGMENT_INPUT_COMPONENTS: 0x9125,
  TIMEOUT_IGNORED: -1,
  MAX_CLIENT_WAIT_TIMEOUT_WEBGL: 0x9247,
};

// ---- Auto-fetch Khronos CTS & Auto-build Goose Host ------------------------

function ensureKhronosCts() {
  const sentinel = path.join(CTS_TESTS_DIR, 'js', 'js-test-pre.js');
  const resSentinel = path.join(CTS_TESTS_DIR, 'resources', 'vertexShader.vert');
  if (fs.existsSync(sentinel) && fs.existsSync(resSentinel)) return;
  console.log('[cts] Cloning KhronosGroup/WebGL (sparse checkout) into vendor/webgl-cts/ ...');
  fs.mkdirSync(path.dirname(CTS_REPO_DIR), { recursive: true });
  if (!fs.existsSync(path.join(CTS_REPO_DIR, '.git'))) {
    execFileSync(
      'git',
      ['clone', '--depth', '1', '--filter=blob:none', '--sparse', 'https://github.com/KhronosGroup/WebGL.git', CTS_REPO_DIR],
      { stdio: 'inherit' },
    );
  }
  execFileSync(
    'git',
    ['-C', CTS_REPO_DIR, 'sparse-checkout', 'set', 'sdk/tests/js', 'sdk/tests/resources', 'sdk/tests/conformance', 'sdk/tests/conformance2'],
    { stdio: 'inherit' },
  );
  if (!fs.existsSync(sentinel)) {
    throw new Error('Failed to fetch Khronos WebGL CTS into ' + CTS_REPO_DIR);
  }
}

function newestMtimeMs(paths) {
  let newest = 0;
  for (const p of paths) {
    if (!fs.existsSync(p)) continue;
    const st = fs.statSync(p);
    if (st.isDirectory()) {
      for (const entry of fs.readdirSync(p)) {
        const sub = path.join(p, entry);
        const sst = fs.statSync(sub);
        if (sst.isFile() && sst.mtimeMs > newest) newest = sst.mtimeMs;
      }
    } else if (st.mtimeMs > newest) {
      newest = st.mtimeMs;
    }
  }
  return newest;
}

function ensureHostBinary() {
  const deps = [
    HOST_SRC,
    path.join(REPO_ROOT, 'webgl.goose'),
    path.join(REPO_ROOT, 'webgl.build'),
    path.join(REPO_ROOT, 'gl'),
    path.join(REPO_ROOT, 'shim'),
  ];
  const srcMtime = newestMtimeMs(deps);
  const binMtime = fs.existsSync(HOST_BIN) ? fs.statSync(HOST_BIN).mtimeMs : 0;
  if (binMtime >= srcMtime && binMtime > 0) return;

  console.log('[cts] Building persistent Goose CTS host -> ' + path.relative(REPO_ROOT, HOST_BIN));
  fs.mkdirSync(path.dirname(HOST_BIN), { recursive: true });
  execFileSync('goose', ['build', '--cc', 'gcc', '-o', HOST_BIN, HOST_SRC], {
    cwd: REPO_ROOT,
    stdio: 'inherit',
  });
}

// ---- Synchronous Worker+SAB IPC Bridge to webgl_cts_host.exe ---------------

class SyncHostBridge {
  constructor(exePath) {
    this.exePath = exePath;
    this.ctrl = new Int32Array(new SharedArrayBuffer(16));
    this.respBuf = new Uint8Array(new SharedArrayBuffer(16 * 1024 * 1024));
    this.worker = null;
    this._seq = 0;
    this._start();
  }

  _start() {
    const workerCode = `
      import { parentPort, workerData } from 'node:worker_threads';
      import { spawn } from 'node:child_process';
      const ctrl = new Int32Array(workerData.ctrl);
      const respBuf = new Uint8Array(workerData.respBuf);
      const child = spawn(workerData.exe, [], { cwd: workerData.cwd, stdio: ['pipe', 'pipe', 'pipe'] });
      let buf = '';
      let exited = false;
      const waiters = [];
      let stderrTail = '';
      child.stdin.on('error', () => { exited = true; });
      child.stderr.on('data', (c) => {
        stderrTail = (stderrTail + c.toString('utf8')).slice(-4096);
      });
      child.on('exit', (code) => {
        exited = true;
        while (waiters.length > 0) {
          waiters.shift()('ERR\\thost_exited_' + code + ':' + stderrTail.replace(/[\\r\\n\\t]+/g, ' '));
        }
      });
      child.stdout.on('data', (chunk) => {
        buf += chunk.toString('utf8');
        let nl;
        while ((nl = buf.indexOf('\\n')) !== -1) {
          const line = buf.slice(0, nl).replace(/\\r$/, '');
          buf = buf.slice(nl + 1);
          if (waiters.length > 0) waiters.shift()(line);
        }
      });
      parentPort.on('message', (msg) => {
        const seq = msg.seq | 0;
        const req = msg.line;
        const reply = (resp) => {
          const bytes = Buffer.from(resp, 'utf8');
          const n = Math.min(bytes.length, respBuf.length);
          respBuf.set(bytes.subarray(0, n), 0);
          Atomics.store(ctrl, 1, n);
          Atomics.store(ctrl, 3, seq);
          Atomics.store(ctrl, 0, 1);
          Atomics.notify(ctrl, 0);
        };
        if (exited || !child.stdin.writable) {
          reply('ERR\\thost_dead');
          return;
        }
        waiters.push(reply);
        try {
          child.stdin.write(req + '\\n');
        } catch {
          exited = true;
          if (waiters.length > 0) waiters.shift()('ERR\\thost_write_failed');
        }
      });
    `;
    this.worker = new Worker(
      new URL('data:text/javascript,' + encodeURIComponent(workerCode)),
      {
        workerData: {
          ctrl: this.ctrl.buffer,
          respBuf: this.respBuf.buffer,
          exe: this.exePath,
          cwd: REPO_ROOT,
        },
      },
    );
    const pong = this.callRaw('PING');
    if (pong !== 'OK\tPONG') {
      throw new Error('webgl_cts_host handshake failed: ' + pong);
    }
  }

  async ensureAlive() {
    try {
      if (this.callRaw('PING') === 'OK\tPONG') return;
    } catch {
      // fall through to restart
    }
    try { await this.worker.terminate(); } catch { /* ignore */ }
    this._start();
  }

  callRaw(line) {
    const seq = ((this._seq + 1) | 0) || 1;
    this._seq = seq;
    Atomics.store(this.ctrl, 0, 0);
    this.worker.postMessage({ seq, line });
    const deadline = performance.now() + 15000;
    while (Atomics.load(this.ctrl, 0) === 0 || Atomics.load(this.ctrl, 3) !== seq) {
      const rem = deadline - performance.now();
      if (rem <= 0) {
        throw new Error('webgl_cts_host RPC timed out on: ' + line.slice(0, 80));
      }
      Atomics.wait(this.ctrl, 0, 0, Math.min(rem, 1000));
    }
    const len = Atomics.load(this.ctrl, 1);
    return Buffer.from(this.respBuf.subarray(0, len)).toString('utf8');
  }

  call(slot, cmd, ...args) {
    const line = args.length > 0
      ? `${slot}\t${cmd}\t${args.join('\t')}`
      : `${slot}\t${cmd}`;
    const resp = this.callRaw(line);
    const parts = resp.split('\t');
    return parts;
  }

  async close() {
    try {
      this.callRaw('QUIT');
    } catch {
      // ignore
    }
    await this.worker.terminate();
  }
}

// ---- Encoding / Decoding Helpers -------------------------------------------

function b64Str(s) {
  if (s === null || s === undefined) return '';
  return Buffer.from(String(s), 'utf8').toString('base64');
}

function unb64Str(b64) {
  if (!b64) return '';
  return Buffer.from(b64, 'base64').toString('utf8');
}

function b64Bytes(u8) {
  if (!u8 || u8.byteLength === 0) return '';
  return Buffer.from(u8.buffer, u8.byteOffset, u8.byteLength).toString('base64');
}

function unb64Bytes(b64) {
  if (!b64) return Buffer.alloc(0);
  return Buffer.from(b64, 'base64');
}

function bitsToF32(u32) {
  const b = new ArrayBuffer(4);
  new DataView(b).setUint32(0, u32 >>> 0, true);
  return new DataView(b).getFloat32(0, true);
}

function toInt32(v) {
  return (Number(v) | 0);
}

function toUint32(v) {
  return (Number(v) >>> 0);
}

function toU64Str(v) {
  if (typeof v === 'bigint') return v < 0n ? '18446744073709551615' : v.toString();
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) return '18446744073709551615';
  return String(Math.trunc(n));
}

function toFloat32Str(v) {
  const f = Math.fround(Number(v));
  if (!Number.isFinite(f)) return '0';
  return String(f);
}

function isBufferSource(v) {
  if (v === null || v === undefined || typeof v !== 'object') return false;
  return ArrayBuffer.isView(v) || types.isAnyArrayBuffer(v);
}

function extractBytes(src, srcOffset, length) {
  if (src === null || src === undefined) return null;
  if (ArrayBuffer.isView(src)) {
    const bpe = src.BYTES_PER_ELEMENT || 1;
    const elemStart = srcOffset ? Number(srcOffset) : 0;
    const totalElems = src.byteLength / bpe;
    if (elemStart < 0 || elemStart > totalElems) return new Uint8Array(0);
    const elemCount = (length !== undefined && length !== 0)
      ? Math.min(Number(length), totalElems - elemStart)
      : (totalElems - elemStart);
    return new Uint8Array(src.buffer, src.byteOffset + elemStart * bpe, Math.max(0, elemCount * bpe));
  }
  if (types.isAnyArrayBuffer(src)) {
    const byteStart = srcOffset ? Number(srcOffset) : 0;
    const byteLen = (length !== undefined && length !== 0)
      ? Math.min(Number(length), src.byteLength - byteStart)
      : (src.byteLength - byteStart);
    return new Uint8Array(src, byteStart, Math.max(0, byteLen));
  }
  return null;
}

function packOffsetsU64(offsetsList, offsetsOffset, drawcount) {
  if (offsetsList === null || offsetsList === undefined) {
    throw new TypeError('Expected Int32Array or sequence');
  }
  const dc = toInt32(drawcount);
  const start = offsetsOffset ? Number(offsetsOffset) : 0;
  const total = offsetsList.length;
  if (dc <= 0) return new Uint8Array(0);
  if (start < 0 || start >= total || start + dc > total) {
    return new Uint8Array(0);
  }
  const offArr = new BigUint64Array(dc);
  for (let i = 0; i < dc; i++) {
    const v = Number(offsetsList[start + i]);
    offArr[i] = (!Number.isFinite(v) || v < 0) ? 0xFFFFFFFFFFFFFFFFn : BigInt(Math.trunc(v));
  }
  return new Uint8Array(offArr.buffer);
}

function parseCssColor(str) {
  const s = String(str || '').trim().toLowerCase();
  const named = {
    black: [0, 0, 0, 255],
    white: [255, 255, 255, 255],
    red: [255, 0, 0, 255],
    green: [0, 128, 0, 255],
    lime: [0, 255, 0, 255],
    blue: [0, 0, 255, 255],
    yellow: [255, 255, 0, 255],
    cyan: [0, 255, 255, 255],
    magenta: [255, 0, 255, 255],
    transparent: [0, 0, 0, 0],
  };
  if (named[s]) return named[s];
  const rgba = s.match(/^rgba?\(\s*([0-9.+-]+)\s*,\s*([0-9.+-]+)\s*,\s*([0-9.+-]+)(?:\s*,\s*([0-9.+-]+))?\s*\)$/);
  if (rgba) {
    const r = Math.min(255, Math.max(0, Math.round(parseFloat(rgba[1]) || 0)));
    const g = Math.min(255, Math.max(0, Math.round(parseFloat(rgba[2]) || 0)));
    const b = Math.min(255, Math.max(0, Math.round(parseFloat(rgba[3]) || 0)));
    const a = rgba[4] !== undefined
      ? Math.min(255, Math.max(0, Math.round(Math.min(1, Math.max(0, parseFloat(rgba[4]) || 0)) * 255)))
      : 255;
    return [r, g, b, a];
  }
  const hex = s.match(/^#([0-9a-f]+)$/);
  if (hex) {
    const h = hex[1];
    if (h.length === 3) {
      return [parseInt(h[0] + h[0], 16), parseInt(h[1] + h[1], 16), parseInt(h[2] + h[2], 16), 255];
    }
    if (h.length === 6) {
      return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 255];
    }
    if (h.length === 8) {
      return [
        parseInt(h.slice(0, 2), 16),
        parseInt(h.slice(2, 4), 16),
        parseInt(h.slice(4, 6), 16),
        parseInt(h.slice(6, 8), 16),
      ];
    }
  }
  return [0, 0, 0, 255];
}

function repackRgbaToFormat(rgba, width, height, format) {
  const count = width * height;
  if (format === 0x1908) return rgba; // RGBA
  if (format === 0x1907) { // RGB
    const out = new Uint8Array(count * 3);
    for (let i = 0; i < count; i++) {
      out[i * 3] = rgba[i * 4];
      out[i * 3 + 1] = rgba[i * 4 + 1];
      out[i * 3 + 2] = rgba[i * 4 + 2];
    }
    return out;
  }
  if (format === 0x1909) { // LUMINANCE
    const out = new Uint8Array(count);
    for (let i = 0; i < count; i++) out[i] = rgba[i * 4];
    return out;
  }
  if (format === 0x1906) { // ALPHA
    const out = new Uint8Array(count);
    for (let i = 0; i < count; i++) out[i] = rgba[i * 4 + 3];
    return out;
  }
  if (format === 0x190A) { // LUMINANCE_ALPHA
    const out = new Uint8Array(count * 2);
    for (let i = 0; i < count; i++) {
      out[i * 2] = rgba[i * 4];
      out[i * 2 + 1] = rgba[i * 4 + 3];
    }
    return out;
  }
  return rgba;
}

function extractDomSourcePixels(source) {
  if (source && typeof source === 'object' && source._ctxType === '2d' && source._ctx) {
    source._ctx._ensureSize();
    const w = Math.max(0, Number(source.width) | 0);
    const h = Math.max(0, Number(source.height) | 0);
    return { width: w, height: h, pixels: source._ctx._pixels };
  }
  if (source && typeof source === 'object' && source.data && ArrayBuffer.isView(source.data)) {
    const w = Math.max(0, Number(source.width) | 0);
    const h = Math.max(0, Number(source.height) | 0);
    return {
      width: w,
      height: h,
      pixels: new Uint8Array(source.data.buffer, source.data.byteOffset, source.data.byteLength),
    };
  }
  if (source && typeof source === 'object' && typeof source.width === 'number' && typeof source.height === 'number') {
    const w = Math.max(0, Number(source.width) | 0);
    const h = Math.max(0, Number(source.height) | 0);
    return { width: w, height: h, pixels: new Uint8Array(w * h * 4) };
  }
  return { width: 1, height: 1, pixels: new Uint8Array(4) };
}

function packTypedArray(TypedCtor, val, srcOffset, srcLength) {
  if (val === null || val === undefined || typeof val === 'number' || typeof val === 'string' || typeof val === 'boolean') {
    throw new TypeError('Expected TypedArray or sequence');
  }
  const hasOffset = srcOffset !== undefined && srcOffset !== 0;
  const hasLen = srcLength !== undefined && srcLength !== 0;
  const start = srcOffset ? Number(srcOffset) : 0;
  const len = hasLen ? Number(srcLength) : undefined;
  if (val instanceof TypedCtor || (val && val.constructor && val.constructor.name === TypedCtor.name)) {
    if (start < 0 || (hasOffset && start >= val.length)) return new Uint8Array(0);
    if (len !== undefined && (len < 0 || start + len > val.length)) return new Uint8Array(0);
    const end = len !== undefined ? start + len : val.length;
    const slice = val.subarray(start, end);
    return new Uint8Array(slice.buffer, slice.byteOffset, slice.byteLength);
  }
  if (typeof val[Symbol.iterator] !== 'function' && typeof val.length !== 'number') {
    throw new TypeError('Expected iterable or Array-like');
  }
  const arr = Array.from(val);
  if (start < 0 || (hasOffset && start >= arr.length)) return new Uint8Array(0);
  if (len !== undefined && (len < 0 || start + len > arr.length)) return new Uint8Array(0);
  const end = len !== undefined ? start + len : arr.length;
  const typed = new TypedCtor(arr.slice(start, end));
  return new Uint8Array(typed.buffer, typed.byteOffset, typed.byteLength);
}

// ---- WebGL Parameter Type Tables -------------------------------------------

const BINDING_HANDLE_PARAMS = new Map([
  [0x8B8D, 'program'],     // CURRENT_PROGRAM
  [0x8894, 'buffer'],      // ARRAY_BUFFER_BINDING
  [0x8895, 'buffer'],      // ELEMENT_ARRAY_BUFFER_BINDING
  [0x8A28, 'buffer'],      // UNIFORM_BUFFER_BINDING
  [0x8F36, 'buffer'],      // COPY_READ_BUFFER_BINDING
  [0x8F37, 'buffer'],      // COPY_WRITE_BUFFER_BINDING
  [0x88ED, 'buffer'],      // PIXEL_PACK_BUFFER_BINDING
  [0x88EF, 'buffer'],      // PIXEL_UNPACK_BUFFER_BINDING
  [0x8C8F, 'buffer'],      // TRANSFORM_FEEDBACK_BUFFER_BINDING
  [0x85B5, 'vao'],         // VERTEX_ARRAY_BINDING
  [0x8CA6, 'fbo'],         // FRAMEBUFFER_BINDING / DRAW_FRAMEBUFFER_BINDING
  [0x8CAA, 'fbo'],         // READ_FRAMEBUFFER_BINDING
  [0x8CA7, 'rbo'],         // RENDERBUFFER_BINDING
  [0x8069, 'texture'],     // TEXTURE_BINDING_2D
  [0x8514, 'texture'],     // TEXTURE_BINDING_CUBE_MAP
  [0x806A, 'texture'],     // TEXTURE_BINDING_3D
  [0x8C1D, 'texture'],     // TEXTURE_BINDING_2D_ARRAY
  [0x8919, 'sampler'],     // SAMPLER_BINDING
  [0x8E25, 'tfb'],         // TRANSFORM_FEEDBACK_BINDING
]);

const STRING_PARAMS = new Set([
  0x1F00, // VENDOR
  0x1F01, // RENDERER
  0x1F02, // VERSION
  0x8B8C, // SHADING_LANGUAGE_VERSION
  0x9245, // UNMASKED_VENDOR_WEBGL
  0x9246, // UNMASKED_RENDERER_WEBGL
]);

const BOOL_PARAMS = new Set([
  0x0BE2, // BLEND
  0x0B71, // DEPTH_TEST
  0x0B90, // STENCIL_TEST
  0x0B44, // CULL_FACE
  0x0C11, // SCISSOR_TEST
  0x0BD0, // DITHER
  0x8037, // POLYGON_OFFSET_FILL
  0x809E, // SAMPLE_ALPHA_TO_COVERAGE
  0x80A0, // SAMPLE_COVERAGE
  0x8C89, // RASTERIZER_DISCARD
  0x8D69, // PRIMITIVE_RESTART_FIXED_INDEX
  0x0B72, // DEPTH_WRITEMASK
  0x80AB, // SAMPLE_COVERAGE_INVERT
  0x9240, // UNPACK_FLIP_Y_WEBGL
  0x9241, // UNPACK_PREMULTIPLY_ALPHA_WEBGL
  0x8DFA, // SHADER_COMPILER
  0x8FBB, // GPU_DISJOINT_EXT
  0x8E24, // TRANSFORM_FEEDBACK_ACTIVE
  0x8E23, // TRANSFORM_FEEDBACK_PAUSED
]);

const FLOAT_PARAMS = new Set([
  0x0B73, // DEPTH_CLEAR_VALUE
  0x0B21, // LINE_WIDTH
  0x8038, // POLYGON_OFFSET_FACTOR
  0x2A00, // POLYGON_OFFSET_UNITS
  0x80AA, // SAMPLE_COVERAGE_VALUE
  0x84FD, // MAX_TEXTURE_LOD_BIAS
  0x84FF, // MAX_TEXTURE_MAX_ANISOTROPY_EXT
]);

const I64_PARAMS = new Set([
  0x8D6B, // MAX_ELEMENT_INDEX
  0x8A30, // MAX_UNIFORM_BLOCK_SIZE
  0x8A31, // MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS
  0x8A33, // MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS
  0x9111, // MAX_SERVER_WAIT_TIMEOUT
  0x9247, // MAX_CLIENT_WAIT_TIMEOUT_WEBGL
  0x8E28, // TIMESTAMP_EXT
]);

const FLOAT_VEC_PARAMS = new Set([
  0x0C22, // COLOR_CLEAR_VALUE
  0x8005, // BLEND_COLOR
  0x0B70, // DEPTH_RANGE
  0x846D, // ALIASED_POINT_SIZE_RANGE
  0x846E, // ALIASED_LINE_WIDTH_RANGE
]);

const INT_VEC_PARAMS = new Set([
  0x0BA2, // VIEWPORT
  0x0C10, // SCISSOR_BOX
  0x0D3A, // MAX_VIEWPORT_DIMS
]);

// ---- WebGL Context & Wrapper Factory (Realm-Aware) -------------------------

function createWebGLClasses(realm, host, slotAllocator, backendMode) {
  const INTERNAL = Symbol('webgl_internal');
  function guardCtor(tok, name) {
    if (tok !== INTERNAL) throw new realm.TypeError(`Illegal constructor: ${name}`);
  }
  class WebGLObject { constructor(tok) { guardCtor(tok, 'WebGLObject'); } }
  class WebGLBuffer extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLFramebuffer extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLProgram extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLRenderbuffer extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLShader extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLTexture extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLQuery extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLSampler extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLSync extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLTransformFeedback extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLVertexArrayObject extends WebGLObject { constructor(tok, ctx, id) { super(tok); this._ctx = ctx; this._id = id; } }
  class WebGLUniformLocation {
    constructor(tok, ctx, progId, loc, linkGen = 0) {
      guardCtor(tok, 'WebGLUniformLocation');
      this._ctx = ctx;
      this._progId = progId;
      this._loc = loc;
      this._linkGen = linkGen;
    }
  }
  class WebGLActiveInfo { constructor(tok, name, size, type) { guardCtor(tok, 'WebGLActiveInfo'); this.name = name; this.size = size; this.type = type; } }
  class WebGLShaderPrecisionFormat {
    constructor(tok, rangeMin, rangeMax, precision) {
      guardCtor(tok, 'WebGLShaderPrecisionFormat');
      this.rangeMin = rangeMin;
      this.rangeMax = rangeMax;
      this.precision = precision;
    }
  }

  function makeFloat32Array(buf) {
    const arr = new realm.Float32Array(buf.byteLength / 4);
    const dv = new DataView(buf.buffer, buf.byteOffset, buf.byteLength);
    for (let i = 0; i < arr.length; i++) arr[i] = dv.getFloat32(i * 4, true);
    return arr;
  }

  function makeInt32Array(buf) {
    const arr = new realm.Int32Array(buf.byteLength / 4);
    const dv = new DataView(buf.buffer, buf.byteOffset, buf.byteLength);
    for (let i = 0; i < arr.length; i++) arr[i] = dv.getInt32(i * 4, true);
    return arr;
  }

  function makeUint32Array(buf) {
    const arr = new realm.Uint32Array(buf.byteLength / 4);
    const dv = new DataView(buf.buffer, buf.byteOffset, buf.byteLength);
    for (let i = 0; i < arr.length; i++) arr[i] = dv.getUint32(i * 4, true);
    return arr;
  }

  class WebGLRenderingContext {
    constructor(tok, canvas, slot, version, width, height) {
      guardCtor(tok, 'WebGLRenderingContext');
      this.canvas = canvas;
      this._slot = slot;
      this._version = version;
      this._width = width;
      this._height = height;
      this._extCache = new Map();
      this._handles = {
        buffer: new Map(),
        texture: new Map(),
        shader: new Map(),
        program: new Map(),
        vao: new Map(),
        fbo: new Map(),
        rbo: new Map(),
        sampler: new Map(),
        query: new Map(),
        sync: new Map(),
        tfb: new Map(),
      };
      this._uniformMeta = new Map(); // key `${progId}:${loc}` -> { type, size }
      this._currentProgramId = 0;
      this._programLinkGen = new Map();
    }

    get drawingBufferWidth() { return this._width; }
    get drawingBufferHeight() { return this._height; }

    _call(cmd, ...args) {
      return host.call(this._slot, cmd, ...args);
    }

    _optIdOf(obj, ExpectedCtor) {
      if (obj === null || obj === undefined) return 0;
      if (ExpectedCtor && !(obj instanceof ExpectedCtor)) {
        throw new realm.TypeError(`Expected ${ExpectedCtor.name} or null`);
      }
      if (obj._ctx !== this) {
        // Cross-context object sentinel (WEBGL_FOREIGN_HANDLE)
        return 0xDEAD0002;
      }
      return obj._id >>> 0;
    }

    _reqIdOf(obj, ExpectedCtor) {
      if (obj === null || obj === undefined || (ExpectedCtor && !(obj instanceof ExpectedCtor))) {
        throw new realm.TypeError(`Expected ${ExpectedCtor ? ExpectedCtor.name : 'WebGLObject'}`);
      }
      if (obj._ctx !== this) {
        // Cross-context object sentinel (WEBGL_FOREIGN_HANDLE)
        return 0xDEAD0002;
      }
      return obj._id >>> 0;
    }

    _wrap(kind, Ctor, rawId) {
      const id = Number(rawId) >>> 0;
      if (id === 0) return null;
      const map = this._handles[kind];
      let obj = map.get(id);
      if (!obj) {
        obj = new Ctor(INTERNAL, this, id);
        map.set(id, obj);
      }
      return obj;
    }

    _lookupWrap(kind, rawId) {
      const id = Number(rawId) >>> 0;
      if (id === 0) return null;
      return this._handles[kind].get(id) || null;
    }

    _resize(w, h) {
      this._width = w;
      this._height = h;
      this._call('RESIZE', w, h);
    }

    // ---- Context / Misc ----
    getContextAttributes() {
      const r = this._call('get_context_attributes');
      if (r[1] !== '1') return null;
      return {
        alpha: r[2] === '1',
        depth: r[3] === '1',
        stencil: r[4] === '1',
        antialias: r[5] === '1',
        premultipliedAlpha: r[6] === '1',
        preserveDrawingBuffer: r[7] === '1',
        failIfMajorPerformanceCaveat: r[8] === '1',
        desynchronized: r[9] === '1',
      };
    }
    isContextLost() { return this._call('is_context_lost')[1] === '1'; }
    getError() { return Number(this._call('get_error')[1]) >>> 0; }
    flush() { this._call('flush'); }
    finish() { this._call('finish'); }
    hint(target, mode) { this._call('hint', toUint32(target), toUint32(mode)); }
    pixelStorei(pname, param) {
      const val = typeof param === 'boolean' ? (param ? 1 : 0) : toInt32(param);
      this._call('pixel_storei', toUint32(pname), val);
    }

    getSupportedExtensions() {
      const r = this._call('get_supported_extensions');
      if (r[1] !== '1') return null;
      const str = unb64Str(r[2]).trim();
      const arr = new realm.Array();
      if (str.length > 0) {
        for (const s of str.split(/\s+/)) arr.push(s);
      }
      return arr;
    }

    getExtension(name) {
      if (typeof name !== 'string' || name.length === 0) return null;
      const lower = name.toLowerCase();
      // Match WebGL case-insensitive extension lookup against supported list
      const supported = this.getSupportedExtensions() || [];
      let canonical = name;
      for (const s of supported) {
        if (s.toLowerCase() === lower) {
          canonical = s;
          break;
        }
      }
      if (this._extCache.has(lower)) return this._extCache.get(lower);
      const r = this._call('get_extension', b64Str(canonical));
      if (r[1] !== '1') return null;
      const extObj = this._buildExtensionObject(canonical);
      this._extCache.set(lower, extObj);
      return extObj;
    }

    _buildExtensionObject(name) {
      const gl = this;
      const lower = name.toLowerCase();
      if (lower === 'webgl_debug_renderer_info') {
        return {
          UNMASKED_VENDOR_WEBGL: 0x9245,
          UNMASKED_RENDERER_WEBGL: 0x9246,
        };
      }
      if (lower === 'ext_texture_filter_anisotropic') {
        return {
          TEXTURE_MAX_ANISOTROPY_EXT: 0x84FE,
          MAX_TEXTURE_MAX_ANISOTROPY_EXT: 0x84FF,
        };
      }
      if (lower === 'webgl_lose_context') {
        return {
          loseContext() { gl._call('lose_context'); },
          restoreContext() { gl._call('restore_context'); },
        };
      }
      if (lower === 'khr_parallel_shader_compile') {
        return {
          COMPLETION_STATUS_KHR: 0x91B1,
        };
      }
      if (lower === 'webgl_multi_draw') {
        return {
          multiDrawArraysWEBGL(mode, firstsList, firstsOffset, countsList, countsOffset, drawcount) {
            const firsts = packTypedArray(Int32Array, firstsList, firstsOffset, drawcount);
            const counts = packTypedArray(Int32Array, countsList, countsOffset, drawcount);
            gl._call('multi_draw_arrays_webgl', toUint32(mode), b64Bytes(firsts), b64Bytes(counts), toInt32(drawcount));
          },
          multiDrawElementsWEBGL(mode, countsList, countsOffset, type, offsetsList, offsetsOffset, drawcount) {
            const counts = packTypedArray(Int32Array, countsList, countsOffset, drawcount);
            const offBytes = packOffsetsU64(offsetsList, offsetsOffset, drawcount);
            gl._call('multi_draw_elements_webgl', toUint32(mode), b64Bytes(counts), toUint32(type), b64Bytes(offBytes), toInt32(drawcount));
          },
          multiDrawArraysInstancedWEBGL(mode, firstsList, firstsOffset, countsList, countsOffset, icList, icOffset, drawcount) {
            const firsts = packTypedArray(Int32Array, firstsList, firstsOffset, drawcount);
            const counts = packTypedArray(Int32Array, countsList, countsOffset, drawcount);
            const ics = packTypedArray(Int32Array, icList, icOffset, drawcount);
            gl._call('multi_draw_arrays_instanced_webgl', toUint32(mode), b64Bytes(firsts), b64Bytes(counts), b64Bytes(ics), toInt32(drawcount));
          },
          multiDrawElementsInstancedWEBGL(mode, countsList, countsOffset, type, offsetsList, offsetsOffset, icList, icOffset, drawcount) {
            const counts = packTypedArray(Int32Array, countsList, countsOffset, drawcount);
            const offBytes = packOffsetsU64(offsetsList, offsetsOffset, drawcount);
            const ics = packTypedArray(Int32Array, icList, icOffset, drawcount);
            gl._call('multi_draw_elements_instanced_webgl', toUint32(mode), b64Bytes(counts), toUint32(type), b64Bytes(offBytes), b64Bytes(ics), toInt32(drawcount));
          },
        };
      }
      if (lower === 'ext_disjoint_timer_query_webgl2') {
        return {
          QUERY_COUNTER_BITS_EXT: 0x8864,
          TIME_ELAPSED_EXT: 0x88BF,
          TIMESTAMP_EXT: 0x8E28,
          GPU_DISJOINT_EXT: 0x8FBB,
          queryCounterEXT(query, target) {
            const qid = gl._reqIdOf(query, WebGLQuery);
            query._isTimerQuery = true;
            gl._call('query_counter_ext', qid, toUint32(target));
          },
        };
      }
      if (lower === 'oes_vertex_array_object') {
        return {
          VERTEX_ARRAY_BINDING_OES: 0x85B5,
          createVertexArrayOES() { return gl._wrap('vao', WebGLVertexArrayObject, gl._call('create_vertex_array')[1]); },
          deleteVertexArrayOES(vao) { gl._call('delete_vertex_array', gl._optIdOf(vao, WebGLVertexArrayObject)); },
          isVertexArrayOES(vao) { return gl._call('is_vertex_array', gl._optIdOf(vao, WebGLVertexArrayObject))[1] === '1'; },
          bindVertexArrayOES(vao) { gl._call('bind_vertex_array', gl._optIdOf(vao, WebGLVertexArrayObject)); },
        };
      }
      if (lower === 'angle_instanced_arrays') {
        return {
          VERTEX_ATTRIB_ARRAY_DIVISOR_ANGLE: 0x88FE,
          drawArraysInstancedANGLE(mode, first, count, primcount) {
            gl._call('draw_arrays_instanced', toUint32(mode), toInt32(first), toInt32(count), toInt32(primcount));
          },
          drawElementsInstancedANGLE(mode, count, type, offset, primcount) {
            gl._call('draw_elements_instanced', toUint32(mode), toInt32(count), toUint32(type), toU64Str(offset), toInt32(primcount));
          },
          vertexAttribDivisorANGLE(index, divisor) {
            gl._call('vertex_attrib_divisor', toUint32(index), toUint32(divisor));
          },
        };
      }
      if (lower === 'oes_standard_derivatives') {
        return {
          FRAGMENT_SHADER_DERIVATIVE_HINT_OES: 0x8B8B,
        };
      }
      if (lower === 'oes_texture_half_float') {
        return {
          HALF_FLOAT_OES: 0x8D61,
        };
      }
      if (lower === 'oes_texture_float') {
        return {};
      }
      if (lower === 'ext_color_buffer_half_float') {
        return {
          RGBA16F_EXT: 0x881A,
          RGB16F_EXT: 0x881B,
          FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE_EXT: 0x8211,
          UNSIGNED_NORMALIZED_EXT: 0x8C17,
        };
      }
      if (lower === 'webgl_color_buffer_float') {
        return {
          RGBA32F_EXT: 0x8814,
          RGB32F_EXT: 0x8815,
          FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE_EXT: 0x8211,
          UNSIGNED_NORMALIZED_EXT: 0x8C17,
        };
      }
      if (lower === 'ext_float_blend') {
        return {};
      }
      return {};
    }

    // ---- Pipeline / Rasterizer / Blend / Stencil / Masks ----
    viewport(x, y, w, h) { this._call('viewport', toInt32(x), toInt32(y), toInt32(w), toInt32(h)); }
    scissor(x, y, w, h) { this._call('scissor', toInt32(x), toInt32(y), toInt32(w), toInt32(h)); }
    clearColor(r, g, b, a) { this._call('clear_color', toFloat32Str(r), toFloat32Str(g), toFloat32Str(b), toFloat32Str(a)); }
    clearDepth(d) { this._call('clear_depth', toFloat32Str(d)); }
    clearStencil(s) { this._call('clear_stencil', toInt32(s)); }
    clear(mask) { this._call('clear', toUint32(mask)); }
    enable(cap) { this._call('enable', toUint32(cap)); }
    disable(cap) { this._call('disable', toUint32(cap)); }
    isEnabled(cap) { return this._call('is_enabled', toUint32(cap))[1] === '1'; }
    colorMask(r, g, b, a) { this._call('color_mask', r ? 1 : 0, g ? 1 : 0, b ? 1 : 0, a ? 1 : 0); }
    depthMask(flag) { this._call('depth_mask', flag ? 1 : 0); }
    stencilMask(mask) { this._call('stencil_mask', toUint32(mask)); }
    stencilMaskSeparate(face, mask) { this._call('stencil_mask_separate', toUint32(face), toUint32(mask)); }
    blendColor(r, g, b, a) { this._call('blend_color', toFloat32Str(r), toFloat32Str(g), toFloat32Str(b), toFloat32Str(a)); }
    blendEquation(mode) { this._call('blend_equation', toUint32(mode)); }
    blendEquationSeparate(rgb, a) { this._call('blend_equation_separate', toUint32(rgb), toUint32(a)); }
    blendFunc(s, d) { this._call('blend_func', toUint32(s), toUint32(d)); }
    blendFuncSeparate(sr, dr, sa, da) { this._call('blend_func_separate', toUint32(sr), toUint32(dr), toUint32(sa), toUint32(da)); }
    depthFunc(fn) { this._call('depth_func', toUint32(fn)); }
    depthRange(n, f) { this._call('depth_range', toFloat32Str(n), toFloat32Str(f)); }
    cullFace(mode) { this._call('cull_face', toUint32(mode)); }
    frontFace(mode) { this._call('front_face', toUint32(mode)); }
    lineWidth(w) { this._call('line_width', toFloat32Str(w)); }
    polygonOffset(f, u) { this._call('polygon_offset', toFloat32Str(f), toFloat32Str(u)); }
    sampleCoverage(v, inv) { this._call('sample_coverage', toFloat32Str(v), inv ? 1 : 0); }
    stencilFunc(fn, ref, mask) { this._call('stencil_func', toUint32(fn), toInt32(ref), toUint32(mask)); }
    stencilFuncSeparate(face, fn, ref, mask) { this._call('stencil_func_separate', toUint32(face), toUint32(fn), toInt32(ref), toUint32(mask)); }
    stencilOp(fail, zfail, zpass) { this._call('stencil_op', toUint32(fail), toUint32(zfail), toUint32(zpass)); }
    stencilOpSeparate(face, fail, zfail, zpass) { this._call('stencil_op_separate', toUint32(face), toUint32(fail), toUint32(zfail), toUint32(zpass)); }

    // ---- Buffers ----
    createBuffer() { return this._wrap('buffer', WebGLBuffer, this._call('create_buffer')[1]); }
    deleteBuffer(buf) { this._call('delete_buffer', this._optIdOf(buf, WebGLBuffer)); }
    isBuffer(buf) { return this._call('is_buffer', this._optIdOf(buf, WebGLBuffer))[1] === '1'; }
    bindBuffer(target, buf) { this._call('bind_buffer', toUint32(target), this._optIdOf(buf, WebGLBuffer)); }
    bufferData(target, dataOrSize, usage, srcOffset, length) {
      const t = toUint32(target);
      const u = toUint32(usage);
      if (dataOrSize === null || dataOrSize === undefined) {
        // Per WebGL spec, null BufferDataSource generates INVALID_VALUE.
        this._call('buffer_data_alloc', t, '18446744073709551615', u);
        return;
      }
      if (isBufferSource(dataOrSize)) {
        const bytes = extractBytes(dataOrSize, srcOffset, length);
        this._call('buffer_data', t, b64Bytes(bytes), u);
        return;
      }
      const n = Number(dataOrSize);
      const sz = Number.isFinite(n) ? Math.trunc(n) : 0;
      if (sz < 0) {
        // Pass negative size as huge u64 so goose-webgl's validation rejects it with INVALID_VALUE
        this._call('buffer_data_alloc', t, '18446744073709551615', u);
        return;
      }
      this._call('buffer_data_alloc', t, String(sz), u);
    }
    bufferSubData(target, offset, srcData, srcOffset, length) {
      if (!isBufferSource(srcData)) {
        throw new realm.TypeError('bufferSubData requires an ArrayBuffer, SharedArrayBuffer, or ArrayBufferView');
      }
      const bytes = extractBytes(srcData, srcOffset, length);
      this._call('buffer_sub_data', toUint32(target), toU64Str(offset), b64Bytes(bytes));
    }
    getBufferParameter(target, pname) {
      const r = this._call('get_buffer_parameter', toUint32(target), toUint32(pname));
      return r[1] === '1' ? Number(r[2]) : null;
    }

    // ---- Shaders & Programs ----
    createShader(type) { return this._wrap('shader', WebGLShader, this._call('create_shader', toUint32(type))[1]); }
    deleteShader(s) { this._call('delete_shader', this._optIdOf(s, WebGLShader)); }
    isShader(s) { return this._call('is_shader', this._optIdOf(s, WebGLShader))[1] === '1'; }
    shaderSource(s, src) { this._call('shader_source', this._reqIdOf(s, WebGLShader), b64Str(src)); }
    compileShader(s) { this._call('compile_shader', this._reqIdOf(s, WebGLShader)); }
    getShaderInfoLog(s) {
      const r = this._call('get_shader_info_log', this._reqIdOf(s, WebGLShader));
      return r[1] === '1' ? unb64Str(r[2]) : null;
    }
    getShaderSource(s) {
      const r = this._call('get_shader_source', this._reqIdOf(s, WebGLShader));
      return r[1] === '1' ? unb64Str(r[2]) : null;
    }
    getShaderParameter(s, pname) {
      const p = toUint32(pname);
      const r = this._call('get_shader_parameter', this._reqIdOf(s, WebGLShader), p);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (p === 0x8B80 || p === 0x8B81 || p === 0x91B1) return v !== 0;
      return v;
    }
    getShaderPrecisionFormat(st, pt) {
      const r = this._call('get_shader_precision_format', toUint32(st), toUint32(pt));
      if (r[1] !== '1') return null;
      return new WebGLShaderPrecisionFormat(INTERNAL, Number(r[2]), Number(r[3]), Number(r[4]));
    }

    createProgram() { return this._wrap('program', WebGLProgram, this._call('create_program')[1]); }
    deleteProgram(p) { this._call('delete_program', this._optIdOf(p, WebGLProgram)); }
    isProgram(p) { return this._call('is_program', this._optIdOf(p, WebGLProgram))[1] === '1'; }
    attachShader(p, s) { this._call('attach_shader', this._reqIdOf(p, WebGLProgram), this._reqIdOf(s, WebGLShader)); }
    detachShader(p, s) { this._call('detach_shader', this._reqIdOf(p, WebGLProgram), this._reqIdOf(s, WebGLShader)); }
    bindAttribLocation(p, idx, name) { this._call('bind_attrib_location', this._reqIdOf(p, WebGLProgram), toUint32(idx), b64Str(name)); }
    linkProgram(p) {
      const pid = this._reqIdOf(p, WebGLProgram);
      this._programLinkGen.set(pid, (this._programLinkGen.get(pid) || 0) + 1);
      this._call('link_program', pid);
    }
    validateProgram(p) { this._call('validate_program', this._reqIdOf(p, WebGLProgram)); }
    useProgram(p) {
      this._call('use_program', this._optIdOf(p, WebGLProgram));
      const cur = this._call('get_parameter_i32', 0x8B8D);
      this._currentProgramId = cur[1] === '1' ? (Number(cur[2]) >>> 0) : 0;
    }
    getProgramInfoLog(p) {
      const r = this._call('get_program_info_log', this._reqIdOf(p, WebGLProgram));
      return r[1] === '1' ? unb64Str(r[2]) : null;
    }
    getProgramParameter(p, pname) {
      const pn = toUint32(pname);
      const r = this._call('get_program_parameter', this._reqIdOf(p, WebGLProgram), pn);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (pn === 0x8B80 || pn === 0x8B82 || pn === 0x8B83 || pn === 0x91B1) return v !== 0;
      return v;
    }
    getAttachedShaders(p) {
      const r = this._call('get_attached_shaders', this._reqIdOf(p, WebGLProgram));
      if (r[1] !== '1') return null;
      const ids = makeUint32Array(unb64Bytes(r[2]));
      const arr = new realm.Array();
      for (let i = 0; i < ids.length; i++) {
        const sh = this._lookupWrap('shader', ids[i]);
        if (sh) arr.push(sh);
      }
      return arr;
    }
    getAttribLocation(p, name) {
      return Number(this._call('get_attrib_location', this._reqIdOf(p, WebGLProgram), b64Str(name))[1]);
    }
    getUniformLocation(p, name) {
      const pid = this._reqIdOf(p, WebGLProgram);
      const loc = Number(this._call('get_uniform_location', pid, b64Str(name))[1]);
      if (loc < 0) return null;
      return new WebGLUniformLocation(INTERNAL, this, pid, loc, this._programLinkGen.get(pid) || 0);
    }
    getActiveAttrib(p, idx) {
      const r = this._call('get_active_attrib', this._reqIdOf(p, WebGLProgram), toUint32(idx));
      if (r[1] !== '1') return null;
      return new WebGLActiveInfo(INTERNAL, unb64Str(r[4]), Number(r[2]), Number(r[3]) >>> 0);
    }
    getActiveUniform(p, idx) {
      const r = this._call('get_active_uniform', this._reqIdOf(p, WebGLProgram), toUint32(idx));
      if (r[1] !== '1') return null;
      return new WebGLActiveInfo(INTERNAL, unb64Str(r[4]), Number(r[2]), Number(r[3]) >>> 0);
    }

    _uniformInfoFor(p, locObj) {
      const count = this.getProgramParameter(p, 0x8B86); // ACTIVE_UNIFORMS
      for (let i = 0; i < count; i++) {
        const info = this.getActiveUniform(p, i);
        if (!info) continue;
        const baseName = info.name.replace(/\[0\]$/, '');
        for (let elem = 0; elem < info.size; elem++) {
          const nm = elem === 0 ? info.name : `${baseName}[${elem}]`;
          const l = this.getUniformLocation(p, nm);
          if (l && l._loc === locObj._loc) return info;
        }
      }
      return null;
    }

    getUniform(p, locObj) {
      const pid = this._reqIdOf(p, WebGLProgram);
      if (locObj === null || locObj === undefined || !(locObj instanceof WebGLUniformLocation)) {
        throw new realm.TypeError('Expected WebGLUniformLocation');
      }
      if (locObj._ctx !== this || locObj._progId !== pid || locObj._linkGen !== (this._programLinkGen.get(pid) || 0)) {
        this._call('RECORD_ERROR', 0x0502); // INVALID_OPERATION
        return null;
      }
      const info = this._uniformInfoFor(p, locObj);
      const ty = info ? info.type : 0x1406;
      const compsMap = {
        0x1406: ['f', 1], 0x8B50: ['f', 2], 0x8B51: ['f', 3], 0x8B52: ['f', 4],
        0x8B5A: ['f', 4], 0x8B5B: ['f', 9], 0x8B5C: ['f', 16],
        0x8B65: ['f', 6], 0x8B66: ['f', 8], 0x8B67: ['f', 6], 0x8B68: ['f', 12],
        0x8B69: ['f', 8], 0x8B6A: ['f', 12],
        0x1404: ['i', 1], 0x8B53: ['i', 2], 0x8B54: ['i', 3], 0x8B55: ['i', 4],
        0x8B56: ['b', 1], 0x8B57: ['b', 2], 0x8B58: ['b', 3], 0x8B59: ['b', 4],
        0x1405: ['u', 1], 0x8DC6: ['u', 2], 0x8DC7: ['u', 3], 0x8DC8: ['u', 4],
        0x8B5E: ['i', 1], 0x8B5F: ['i', 1], 0x8B60: ['i', 1], 0x8B62: ['i', 1],
        0x8DC1: ['i', 1], 0x8DC4: ['i', 1], 0x8DC5: ['i', 1],
        0x8DCA: ['i', 1], 0x8DCB: ['i', 1], 0x8DCC: ['i', 1], 0x8DCF: ['i', 1],
        0x8DD2: ['i', 1], 0x8DD3: ['i', 1], 0x8DD4: ['i', 1], 0x8DD7: ['i', 1],
      };
      const [kind, n] = compsMap[ty] || ['f', 1];
      if (kind === 'f') {
        const r = this._call('get_uniform_fv', pid, locObj._loc, n);
        if (r[1] !== '1') return null;
        const arr = makeFloat32Array(unb64Bytes(r[2]));
        return n === 1 ? arr[0] : arr;
      }
      if (kind === 'u') {
        const r = this._call('get_uniform_uiv', pid, locObj._loc, n);
        if (r[1] !== '1') return null;
        const arr = makeUint32Array(unb64Bytes(r[2]));
        return n === 1 ? arr[0] : arr;
      }
      const r = this._call('get_uniform_iv', pid, locObj._loc, n);
      if (r[1] !== '1') return null;
      const arr = makeInt32Array(unb64Bytes(r[2]));
      if (kind === 'b') {
        if (n === 1) return arr[0] !== 0;
        const out = new realm.Array();
        for (let i = 0; i < n; i++) out.push(arr[i] !== 0);
        return out;
      }
      return n === 1 ? arr[0] : arr;
    }

    // ---- Uniforms ----
    _locId(loc) {
      if (loc === null || loc === undefined) return null;
      if (!(loc instanceof WebGLUniformLocation)) {
        throw new realm.TypeError('Expected WebGLUniformLocation or null');
      }
      if (loc._ctx !== this || loc._progId !== this._currentProgramId || loc._linkGen !== (this._programLinkGen.get(loc._progId) || 0)) {
        return -2;
      }
      return loc._loc;
    }
    uniform1i(loc, x) { const l = this._locId(loc); if (l !== null) this._call('uniform1i', l, toInt32(x)); }
    uniform2i(loc, x, y) { const l = this._locId(loc); if (l !== null) this._call('uniform2i', l, toInt32(x), toInt32(y)); }
    uniform3i(loc, x, y, z) { const l = this._locId(loc); if (l !== null) this._call('uniform3i', l, toInt32(x), toInt32(y), toInt32(z)); }
    uniform4i(loc, x, y, z, w) { const l = this._locId(loc); if (l !== null) this._call('uniform4i', l, toInt32(x), toInt32(y), toInt32(z), toInt32(w)); }
    uniform1iv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform1iv', l, b64Bytes(packTypedArray(Int32Array, v, so, sl))); }
    uniform2iv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform2iv', l, b64Bytes(packTypedArray(Int32Array, v, so, sl))); }
    uniform3iv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform3iv', l, b64Bytes(packTypedArray(Int32Array, v, so, sl))); }
    uniform4iv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform4iv', l, b64Bytes(packTypedArray(Int32Array, v, so, sl))); }
    uniform1f(loc, x) { const l = this._locId(loc); if (l !== null) this._call('uniform1f', l, toFloat32Str(x)); }
    uniform2f(loc, x, y) { const l = this._locId(loc); if (l !== null) this._call('uniform2f', l, toFloat32Str(x), toFloat32Str(y)); }
    uniform3f(loc, x, y, z) { const l = this._locId(loc); if (l !== null) this._call('uniform3f', l, toFloat32Str(x), toFloat32Str(y), toFloat32Str(z)); }
    uniform4f(loc, x, y, z, w) { const l = this._locId(loc); if (l !== null) this._call('uniform4f', l, toFloat32Str(x), toFloat32Str(y), toFloat32Str(z), toFloat32Str(w)); }
    uniform1fv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform1fv', l, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniform2fv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform2fv', l, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniform3fv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform3fv', l, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniform4fv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform4fv', l, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix2fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix2fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix3fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix3fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix4fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix4fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }

    // ---- Vertex Attribs ----
    enableVertexAttribArray(idx) { this._call('enable_vertex_attrib_array', toUint32(idx)); }
    disableVertexAttribArray(idx) { this._call('disable_vertex_attrib_array', toUint32(idx)); }
    vertexAttribPointer(idx, size, type, norm, stride, offset) {
      this._call('vertex_attrib_pointer', toUint32(idx), toInt32(size), toUint32(type), norm ? 1 : 0, toInt32(stride), toU64Str(offset));
    }
    vertexAttrib1f(i, x) { this._call('vertex_attrib1f', toUint32(i), toFloat32Str(x)); }
    vertexAttrib2f(i, x, y) { this._call('vertex_attrib2f', toUint32(i), toFloat32Str(x), toFloat32Str(y)); }
    vertexAttrib3f(i, x, y, z) { this._call('vertex_attrib3f', toUint32(i), toFloat32Str(x), toFloat32Str(y), toFloat32Str(z)); }
    vertexAttrib4f(i, x, y, z, w) { this._call('vertex_attrib4f', toUint32(i), toFloat32Str(x), toFloat32Str(y), toFloat32Str(z), toFloat32Str(w)); }
    vertexAttrib1fv(i, v) { this._call('vertex_attrib1fv', toUint32(i), b64Bytes(packTypedArray(Float32Array, v))); }
    vertexAttrib2fv(i, v) { this._call('vertex_attrib2fv', toUint32(i), b64Bytes(packTypedArray(Float32Array, v))); }
    vertexAttrib3fv(i, v) { this._call('vertex_attrib3fv', toUint32(i), b64Bytes(packTypedArray(Float32Array, v))); }
    vertexAttrib4fv(i, v) { this._call('vertex_attrib4fv', toUint32(i), b64Bytes(packTypedArray(Float32Array, v))); }
    getVertexAttrib(idx, pname) {
      const i = toUint32(idx);
      const p = toUint32(pname);
      if (p === 0x8626) { // CURRENT_VERTEX_ATTRIB
        const r = this._call('get_vertex_attrib_fv', i, p);
        return r[1] === '1' ? makeFloat32Array(unb64Bytes(r[2])) : null;
      }
      const r = this._call('get_vertex_attrib_i32', i, p);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (p === 0x889F) return this._lookupWrap('buffer', v); // VERTEX_ATTRIB_ARRAY_BUFFER_BINDING
      if (p === 0x8622 || p === 0x886A || p === 0x88FD) return v !== 0;
      return v;
    }
    getVertexAttribOffset(idx, pname) {
      return Number(this._call('get_vertex_attrib_offset', toUint32(idx), toUint32(pname))[1]);
    }

    // ---- Textures ----
    createTexture() { return this._wrap('texture', WebGLTexture, this._call('create_texture')[1]); }
    deleteTexture(t) { this._call('delete_texture', this._optIdOf(t, WebGLTexture)); }
    isTexture(t) { return this._call('is_texture', this._optIdOf(t, WebGLTexture))[1] === '1'; }
    activeTexture(u) { this._call('active_texture', toUint32(u)); }
    bindTexture(target, t) { this._call('bind_texture', toUint32(target), this._optIdOf(t, WebGLTexture)); }
    texImage2D(target, level, internalformat, width, height, border, format, type, pixels, srcOffset) {
      if (arguments.length === 6) {
        const fmt6 = toUint32(width);
        const type6 = toUint32(height);
        const src = extractDomSourcePixels(border);
        const repacked = repackRgbaToFormat(src.pixels, src.width, src.height, fmt6);
        this._call('tex_image_2d', toUint32(target), toInt32(level), toUint32(internalformat), src.width, src.height, 0, fmt6, type6, b64Bytes(repacked));
        return;
      }
      if (typeof pixels === 'number') {
        this._call('tex_image_2d_pbo', toUint32(target), toInt32(level), toUint32(internalformat), toInt32(width), toInt32(height), toInt32(border), toUint32(format), toUint32(type), toU64Str(pixels));
        return;
      }
      const bytes = extractBytes(pixels, srcOffset);
      this._call('tex_image_2d', toUint32(target), toInt32(level), toUint32(internalformat), toInt32(width), toInt32(height), toInt32(border), toUint32(format), toUint32(type), b64Bytes(bytes));
    }
    texSubImage2D(target, level, xoff, yoff, width, height, format, type, pixels, srcOffset) {
      if (arguments.length === 7) {
        const fmt7 = toUint32(width);
        const type7 = toUint32(height);
        const src = extractDomSourcePixels(format);
        const repacked = repackRgbaToFormat(src.pixels, src.width, src.height, fmt7);
        this._call('tex_sub_image_2d', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), src.width, src.height, fmt7, type7, b64Bytes(repacked));
        return;
      }
      if (typeof pixels === 'number') {
        this._call('tex_sub_image_2d_pbo', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(width), toInt32(height), toUint32(format), toUint32(type), toU64Str(pixels));
        return;
      }
      const bytes = extractBytes(pixels, srcOffset);
      this._call('tex_sub_image_2d', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(width), toInt32(height), toUint32(format), toUint32(type), b64Bytes(bytes));
    }
    copyTexImage2D(target, level, internalformat, x, y, w, h, border) {
      this._call('copy_tex_image_2d', toUint32(target), toInt32(level), toUint32(internalformat), toInt32(x), toInt32(y), toInt32(w), toInt32(h), toInt32(border));
    }
    copyTexSubImage2D(target, level, xoff, yoff, x, y, w, h) {
      this._call('copy_tex_sub_image_2d', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(x), toInt32(y), toInt32(w), toInt32(h));
    }
    compressedTexImage2D(target, level, internalformat, w, h, border, dataOrSize, srcOffsetOrPbo, srcLengthOverride) {
      if (typeof dataOrSize === 'number') {
        this._call('compressed_tex_image_2d_pbo', toUint32(target), toInt32(level), toUint32(internalformat), toInt32(w), toInt32(h), toInt32(border), toInt32(dataOrSize), toU64Str(srcOffsetOrPbo));
        return;
      }
      const bytes = extractBytes(dataOrSize, srcOffsetOrPbo, srcLengthOverride);
      this._call('compressed_tex_image_2d', toUint32(target), toInt32(level), toUint32(internalformat), toInt32(w), toInt32(h), toInt32(border), b64Bytes(bytes));
    }
    compressedTexSubImage2D(target, level, xoff, yoff, w, h, format, dataOrSize, srcOffsetOrPbo, srcLengthOverride) {
      if (typeof dataOrSize === 'number') {
        this._call('compressed_tex_sub_image_2d_pbo', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(w), toInt32(h), toUint32(format), toInt32(dataOrSize), toU64Str(srcOffsetOrPbo));
        return;
      }
      const bytes = extractBytes(dataOrSize, srcOffsetOrPbo, srcLengthOverride);
      this._call('compressed_tex_sub_image_2d', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(w), toInt32(h), toUint32(format), b64Bytes(bytes));
    }
    texParameteri(target, pname, param) { this._call('tex_parameteri', toUint32(target), toUint32(pname), toInt32(param)); }
    texParameterf(target, pname, param) { this._call('tex_parameterf', toUint32(target), toUint32(pname), toFloat32Str(param)); }
    getTexParameter(target, pname) {
      const p = toUint32(pname);
      if (p === 0x813A || p === 0x813B || p === 0x84FE) {
        const r = this._call('get_tex_parameter_f32', toUint32(target), p);
        return r[1] === '1' ? bitsToF32(Number(r[2])) : null;
      }
      const r = this._call('get_tex_parameter_i32', toUint32(target), p);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (p === 0x912F) return v !== 0; // TEXTURE_IMMUTABLE_FORMAT
      return v;
    }
    generateMipmap(target) { this._call('generate_mipmap', toUint32(target)); }

    // ---- Framebuffers & Renderbuffers ----
    createFramebuffer() { return this._wrap('fbo', WebGLFramebuffer, this._call('create_framebuffer')[1]); }
    deleteFramebuffer(f) { this._call('delete_framebuffer', this._optIdOf(f, WebGLFramebuffer)); }
    isFramebuffer(f) { return this._call('is_framebuffer', this._optIdOf(f, WebGLFramebuffer))[1] === '1'; }
    bindFramebuffer(target, f) { this._call('bind_framebuffer', toUint32(target), this._optIdOf(f, WebGLFramebuffer)); }
    framebufferTexture2D(target, att, texTarget, tex, level) {
      this._call('framebuffer_texture_2d', toUint32(target), toUint32(att), toUint32(texTarget), this._optIdOf(tex, WebGLTexture), toInt32(level));
    }
    framebufferRenderbuffer(target, att, rboTarget, rbo) {
      this._call('framebuffer_renderbuffer', toUint32(target), toUint32(att), toUint32(rboTarget), this._optIdOf(rbo, WebGLRenderbuffer));
    }
    checkFramebufferStatus(target) {
      return Number(this._call('check_framebuffer_status', toUint32(target))[1]) >>> 0;
    }
    getFramebufferAttachmentParameter(target, att, pname) {
      const p = toUint32(pname);
      const r = this._call('get_framebuffer_attachment_parameter', toUint32(target), toUint32(att), p);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (p === 0x8CD1) { // FRAMEBUFFER_ATTACHMENT_OBJECT_NAME
        const rt = this._call('get_framebuffer_attachment_parameter', toUint32(target), toUint32(att), 0x8CD0);
        if (rt[1] !== '1') return null;
        const ty = Number(rt[2]);
        if (ty === 0x8D41) return this._lookupWrap('rbo', v);
        if (ty === 0x1702) return this._lookupWrap('texture', v);
        return null;
      }
      return v;
    }

    createRenderbuffer() { return this._wrap('rbo', WebGLRenderbuffer, this._call('create_renderbuffer')[1]); }
    deleteRenderbuffer(r) { this._call('delete_renderbuffer', this._optIdOf(r, WebGLRenderbuffer)); }
    isRenderbuffer(r) { return this._call('is_renderbuffer', this._optIdOf(r, WebGLRenderbuffer))[1] === '1'; }
    bindRenderbuffer(target, r) { this._call('bind_renderbuffer', toUint32(target), this._optIdOf(r, WebGLRenderbuffer)); }
    renderbufferStorage(target, fmt, w, h) {
      this._call('renderbuffer_storage', toUint32(target), toUint32(fmt), toInt32(w), toInt32(h));
    }
    getRenderbufferParameter(target, pname) {
      const r = this._call('get_renderbuffer_parameter', toUint32(target), toUint32(pname));
      return r[1] === '1' ? Number(r[2]) : null;
    }

    // ---- Draw & ReadPixels ----
    drawArrays(mode, first, count) { this._call('draw_arrays', toUint32(mode), toInt32(first), toInt32(count)); }
    drawElements(mode, count, type, offset) { this._call('draw_elements', toUint32(mode), toInt32(count), toUint32(type), toU64Str(offset)); }
    readPixels(x, y, w, h, fmt, type, dstOrOffset, dstOffset) {
      if (typeof dstOrOffset === 'number') {
        this._call('read_pixels_pbo', toInt32(x), toInt32(y), toInt32(w), toInt32(h), toUint32(fmt), toUint32(type), toU64Str(dstOrOffset));
        return;
      }
      if (!dstOrOffset || !ArrayBuffer.isView(dstOrOffset)) {
        this._call('read_pixels', toInt32(x), toInt32(y), toInt32(w), toInt32(h), toUint32(fmt), toUint32(type), 0);
        return;
      }
      const bpe = dstOrOffset.BYTES_PER_ELEMENT || 1;
      const byteOff = (dstOffset ? Number(dstOffset) : 0) * bpe;
      const avail = Math.max(0, dstOrOffset.byteLength - byteOff);
      const dstU8 = new Uint8Array(dstOrOffset.buffer, dstOrOffset.byteOffset + byteOff, avail);
      const r = this._call('read_pixels', toInt32(x), toInt32(y), toInt32(w), toInt32(h), toUint32(fmt), toUint32(type), avail, b64Bytes(dstU8));
      const raw = unb64Bytes(r[1]);
      if (raw.length > 0 && avail > 0) {
        dstU8.set(raw.subarray(0, avail));
      }
    }

    // ---- State Queries ----
    getParameter(pname) {
      const p = toUint32(pname);
      if (BINDING_HANDLE_PARAMS.has(p)) {
        const kind = BINDING_HANDLE_PARAMS.get(p);
        const r = this._call('get_parameter_i32', p);
        if (r[1] !== '1') return null;
        const h = Number(r[2]) >>> 0;
        return this._lookupWrap(kind, h);
      }
      if (STRING_PARAMS.has(p)) {
        const r = this._call('get_parameter_str', p);
        return r[1] === '1' ? unb64Str(r[2]) : null;
      }
      if (BOOL_PARAMS.has(p)) {
        const r = this._call('get_parameter_bool', p);
        return r[1] === '1' ? (r[2] === '1') : null;
      }
      if (FLOAT_PARAMS.has(p)) {
        const r = this._call('get_parameter_f32', p);
        return r[1] === '1' ? bitsToF32(Number(r[2])) : null;
      }
      if (I64_PARAMS.has(p)) {
        const r = this._call('get_parameter_i64', p);
        return r[1] === '1' ? Number(r[2]) : null;
      }
      if (p === 0x0C23) { // COLOR_WRITEMASK -> [bool, bool, bool, bool]
        const r = this._call('get_parameter_iv', p);
        if (r[1] !== '1') return null;
        const iv = makeInt32Array(unb64Bytes(r[2]));
        const out = new realm.Array();
        for (let i = 0; i < iv.length; i++) out.push(iv[i] !== 0);
        return out;
      }
      if (p === 0x86A3) { // COMPRESSED_TEXTURE_FORMATS -> Uint32Array
        const r = this._call('get_parameter_iv', p);
        return r[1] === '1' ? makeUint32Array(unb64Bytes(r[2])) : null;
      }
      if (INT_VEC_PARAMS.has(p)) {
        const r = this._call('get_parameter_iv', p);
        return r[1] === '1' ? makeInt32Array(unb64Bytes(r[2])) : null;
      }
      if (FLOAT_VEC_PARAMS.has(p)) {
        const r = this._call('get_parameter_fv', p);
        return r[1] === '1' ? makeFloat32Array(unb64Bytes(r[2])) : null;
      }
      // Unsigned mask params (STENCIL_VALUE_MASK, STENCIL_WRITEMASK, STENCIL_BACK_*)
      if (p === 0x0B93 || p === 0x0B98 || p === 0x8CA4 || p === 0x8CA5) {
        const r = this._call('get_parameter_i32', p);
        return r[1] === '1' ? (Number(r[2]) >>> 0) : null;
      }
      const r = this._call('get_parameter_i32', p);
      return r[1] === '1' ? Number(r[2]) : null;
    }
  }

  class WebGL2RenderingContext extends WebGLRenderingContext {
    // ---- Buffers & Indexed Bindings ----
    copyBufferSubData(rt, wt, ro, wo, sz) {
      this._call('copy_buffer_sub_data', toUint32(rt), toUint32(wt), toU64Str(ro), toU64Str(wo), toU64Str(sz));
    }
    getBufferSubData(target, srcByteOffset, dstBuffer, dstOffset, length) {
      if (!dstBuffer || !ArrayBuffer.isView(dstBuffer)) {
        throw new realm.TypeError('getBufferSubData requires an ArrayBufferView');
      }
      const bpe = dstBuffer.BYTES_PER_ELEMENT || 1;
      const startElem = dstOffset !== undefined ? toUint32(dstOffset) : 0;
      const totalElems = dstBuffer.byteLength / bpe;
      const reqLen = length !== undefined ? toUint32(length) : 0;
      if (startElem > totalElems || (reqLen > 0 && startElem + reqLen > totalElems)) {
        this._call('RECORD_ERROR', 0x0501); // INVALID_VALUE
        return;
      }
      const elemCount = reqLen > 0 ? reqLen : (totalElems - startElem);
      const byteLen = elemCount * bpe;
      const r = this._call('get_buffer_sub_data', toUint32(target), toU64Str(srcByteOffset), byteLen);
      if (r[1] === '1' && byteLen > 0) {
        const raw = unb64Bytes(r[2]);
        const dstU8 = new Uint8Array(dstBuffer.buffer, dstBuffer.byteOffset + startElem * bpe, byteLen);
        dstU8.set(raw.subarray(0, byteLen));
      }
    }
    bindBufferBase(target, idx, buf) { this._call('bind_buffer_base', toUint32(target), toUint32(idx), this._optIdOf(buf, WebGLBuffer)); }
    bindBufferRange(target, idx, buf, off, sz) {
      this._call('bind_buffer_range', toUint32(target), toUint32(idx), this._optIdOf(buf, WebGLBuffer), toU64Str(off), toU64Str(sz));
    }
    getIndexedParameter(target, idx) {
      const t = toUint32(target);
      const r = this._call('get_indexed_parameter', t, toUint32(idx));
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (t === 0x8A28 || t === 0x8C8F) return this._lookupWrap('buffer', v);
      return v;
    }

    // ---- VAOs & Integer/Instanced Attribs ----
    createVertexArray() { return this._wrap('vao', WebGLVertexArrayObject, this._call('create_vertex_array')[1]); }
    deleteVertexArray(v) { this._call('delete_vertex_array', this._optIdOf(v, WebGLVertexArrayObject)); }
    isVertexArray(v) { return this._call('is_vertex_array', this._optIdOf(v, WebGLVertexArrayObject))[1] === '1'; }
    bindVertexArray(v) { this._call('bind_vertex_array', this._optIdOf(v, WebGLVertexArrayObject)); }
    vertexAttribDivisor(idx, div) { this._call('vertex_attrib_divisor', toUint32(idx), toUint32(div)); }
    vertexAttribIPointer(idx, size, type, stride, offset) {
      this._call('vertex_attrib_ipointer', toUint32(idx), toInt32(size), toUint32(type), toInt32(stride), toU64Str(offset));
    }
    vertexAttribI4i(i, x, y, z, w) { this._call('vertex_attrib_i4i', toUint32(i), toInt32(x), toInt32(y), toInt32(z), toInt32(w)); }
    vertexAttribI4iv(i, v) { this._call('vertex_attrib_i4iv', toUint32(i), b64Bytes(packTypedArray(Int32Array, v))); }
    vertexAttribI4ui(i, x, y, z, w) { this._call('vertex_attrib_i4ui', toUint32(i), toUint32(x), toUint32(y), toUint32(z), toUint32(w)); }
    vertexAttribI4uiv(i, v) { this._call('vertex_attrib_i4uiv', toUint32(i), b64Bytes(packTypedArray(Uint32Array, v))); }

    // ---- WebGL 2.0 Uniforms & UBOs ----
    uniform1ui(loc, x) { const l = this._locId(loc); if (l !== null) this._call('uniform1ui', l, toUint32(x)); }
    uniform2ui(loc, x, y) { const l = this._locId(loc); if (l !== null) this._call('uniform2ui', l, toUint32(x), toUint32(y)); }
    uniform3ui(loc, x, y, z) { const l = this._locId(loc); if (l !== null) this._call('uniform3ui', l, toUint32(x), toUint32(y), toUint32(z)); }
    uniform4ui(loc, x, y, z, w) { const l = this._locId(loc); if (l !== null) this._call('uniform4ui', l, toUint32(x), toUint32(y), toUint32(z), toUint32(w)); }
    uniform1uiv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform1uiv', l, b64Bytes(packTypedArray(Uint32Array, v, so, sl))); }
    uniform2uiv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform2uiv', l, b64Bytes(packTypedArray(Uint32Array, v, so, sl))); }
    uniform3uiv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform3uiv', l, b64Bytes(packTypedArray(Uint32Array, v, so, sl))); }
    uniform4uiv(loc, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform4uiv', l, b64Bytes(packTypedArray(Uint32Array, v, so, sl))); }
    uniformMatrix2x3fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix2x3fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix3x2fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix3x2fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix2x4fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix2x4fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix4x2fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix4x2fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix3x4fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix3x4fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }
    uniformMatrix4x3fv(loc, tr, v, so, sl) { const l = this._locId(loc); if (l !== null) this._call('uniform_matrix4x3fv', l, tr ? 1 : 0, b64Bytes(packTypedArray(Float32Array, v, so, sl))); }

    getUniformIndices(p, names) {
      const list = Array.from(names || []);
      const b64s = list.map((s) => b64Str(s));
      const r = this._call('get_uniform_indices', this._reqIdOf(p, WebGLProgram), list.length, ...b64s);
      if (r[1] !== '1') return null;
      const u32 = makeUint32Array(unb64Bytes(r[2]));
      const out = new realm.Array();
      for (let i = 0; i < u32.length; i++) out.push(u32[i]);
      return out;
    }
    getActiveUniforms(p, indices, pname) {
      const idxBytes = packTypedArray(Uint32Array, indices);
      const pn = toUint32(pname);
      const r = this._call('get_active_uniforms', this._reqIdOf(p, WebGLProgram), b64Bytes(idxBytes), pn);
      if (r[1] !== '1') return null;
      const iv = makeInt32Array(unb64Bytes(r[2]));
      const out = new realm.Array();
      for (let i = 0; i < iv.length; i++) {
        out.push(pn === 0x8A3E ? (iv[i] !== 0) : iv[i]);
      }
      return out;
    }
    getUniformBlockIndex(p, name) {
      return Number(this._call('get_uniform_block_index', this._reqIdOf(p, WebGLProgram), b64Str(name))[1]) >>> 0;
    }
    getActiveUniformBlockParameter(p, blockIdx, pname) {
      const pid = this._reqIdOf(p, WebGLProgram);
      const bidx = toUint32(blockIdx);
      const pn = toUint32(pname);
      if (pn === 0x8A43) { // UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES
        const rc = this._call('get_active_uniform_block_parameter', pid, bidx, 0x8A42);
        if (rc[1] !== '1') return null;
        const cnt = Number(rc[2]);
        const r = this._call('get_active_uniform_block_indices', pid, bidx, Math.max(0, cnt));
        return r[1] === '1' ? makeUint32Array(unb64Bytes(r[2])) : null;
      }
      const r = this._call('get_active_uniform_block_parameter', pid, bidx, pn);
      if (r[1] !== '1') return null;
      const v = Number(r[2]);
      if (pn === 0x8A44 || pn === 0x8A46) return v !== 0;
      return v;
    }
    getActiveUniformBlockName(p, blockIdx) {
      const r = this._call('get_active_uniform_block_name', this._reqIdOf(p, WebGLProgram), toUint32(blockIdx));
      return r[1] === '1' ? unb64Str(r[2]) : null;
    }
    uniformBlockBinding(p, blockIdx, binding) {
      this._call('uniform_block_binding', this._reqIdOf(p, WebGLProgram), toUint32(blockIdx), toUint32(binding));
    }
    getFragDataLocation(p, name) {
      return Number(this._call('get_frag_data_location', this._reqIdOf(p, WebGLProgram), b64Str(name))[1]);
    }

    // ---- WebGL 2.0 Textures & Samplers ----
    texStorage2D(target, levels, fmt, w, h) {
      this._call('tex_storage_2d', toUint32(target), toInt32(levels), toUint32(fmt), toInt32(w), toInt32(h));
    }
    texStorage3D(target, levels, fmt, w, h, d) {
      this._call('tex_storage_3d', toUint32(target), toInt32(levels), toUint32(fmt), toInt32(w), toInt32(h), toInt32(d));
    }
    texImage3D(target, level, fmt, w, h, d, border, format, type, pixels, srcOffset) {
      if (typeof pixels === 'number') {
        this._call('tex_image_3d_pbo', toUint32(target), toInt32(level), toUint32(fmt), toInt32(w), toInt32(h), toInt32(d), toInt32(border), toUint32(format), toUint32(type), toU64Str(pixels));
        return;
      }
      const bytes = extractBytes(pixels, srcOffset);
      this._call('tex_image_3d', toUint32(target), toInt32(level), toUint32(fmt), toInt32(w), toInt32(h), toInt32(d), toInt32(border), toUint32(format), toUint32(type), b64Bytes(bytes));
    }
    texSubImage3D(target, level, x, y, z, w, h, d, format, type, pixels, srcOffset) {
      if (typeof pixels === 'number') {
        this._call('tex_sub_image_3d_pbo', toUint32(target), toInt32(level), toInt32(x), toInt32(y), toInt32(z), toInt32(w), toInt32(h), toInt32(d), toUint32(format), toUint32(type), toU64Str(pixels));
        return;
      }
      const bytes = extractBytes(pixels, srcOffset);
      this._call('tex_sub_image_3d', toUint32(target), toInt32(level), toInt32(x), toInt32(y), toInt32(z), toInt32(w), toInt32(h), toInt32(d), toUint32(format), toUint32(type), b64Bytes(bytes));
    }
    copyTexSubImage3D(target, level, xoff, yoff, zoff, x, y, w, h) {
      this._call('copy_tex_sub_image_3d', toUint32(target), toInt32(level), toInt32(xoff), toInt32(yoff), toInt32(zoff), toInt32(x), toInt32(y), toInt32(w), toInt32(h));
    }
    compressedTexImage3D(target, level, fmt, w, h, d, border, dataOrSize, srcOffOrPbo, srcLen) {
      if (typeof dataOrSize === 'number') {
        this._call('compressed_tex_image_3d_pbo', toUint32(target), toInt32(level), toUint32(fmt), toInt32(w), toInt32(h), toInt32(d), toInt32(border), toInt32(dataOrSize), toU64Str(srcOffOrPbo));
        return;
      }
      const bytes = extractBytes(dataOrSize, srcOffOrPbo, srcLen);
      this._call('compressed_tex_image_3d', toUint32(target), toInt32(level), toUint32(fmt), toInt32(w), toInt32(h), toInt32(d), toInt32(border), b64Bytes(bytes));
    }
    compressedTexSubImage3D(target, level, x, y, z, w, h, d, fmt, dataOrSize, srcOffOrPbo, srcLen) {
      if (typeof dataOrSize === 'number') {
        this._call('compressed_tex_sub_image_3d_pbo', toUint32(target), toInt32(level), toInt32(x), toInt32(y), toInt32(z), toInt32(w), toInt32(h), toInt32(d), toUint32(fmt), toInt32(dataOrSize), toU64Str(srcOffOrPbo));
        return;
      }
      const bytes = extractBytes(dataOrSize, srcOffOrPbo, srcLen);
      this._call('compressed_tex_sub_image_3d', toUint32(target), toInt32(level), toInt32(x), toInt32(y), toInt32(z), toInt32(w), toInt32(h), toInt32(d), toUint32(fmt), b64Bytes(bytes));
    }
    createSampler() { return this._wrap('sampler', WebGLSampler, this._call('create_sampler')[1]); }
    deleteSampler(s) { this._call('delete_sampler', this._optIdOf(s, WebGLSampler)); }
    isSampler(s) { return this._call('is_sampler', this._optIdOf(s, WebGLSampler))[1] === '1'; }
    bindSampler(unit, s) { this._call('bind_sampler', toUint32(unit), this._optIdOf(s, WebGLSampler)); }
    samplerParameteri(s, pname, param) { this._call('sampler_parameteri', this._reqIdOf(s, WebGLSampler), toUint32(pname), toInt32(param)); }
    samplerParameterf(s, pname, param) { this._call('sampler_parameterf', this._reqIdOf(s, WebGLSampler), toUint32(pname), toFloat32Str(param)); }
    getSamplerParameter(s, pname) {
      const sid = this._reqIdOf(s, WebGLSampler);
      const p = toUint32(pname);
      if (p === 0x813A || p === 0x813B || p === 0x84FE) {
        const r = this._call('get_sampler_parameter_f32', sid, p);
        return r[1] === '1' ? bitsToF32(Number(r[2])) : null;
      }
      const r = this._call('get_sampler_parameter_i32', sid, p);
      return r[1] === '1' ? Number(r[2]) : null;
    }

    // ---- WebGL 2.0 FBO / RBO / Draw ----
    renderbufferStorageMultisample(target, samples, fmt, w, h) {
      this._call('renderbuffer_storage_multisample', toUint32(target), toInt32(samples), toUint32(fmt), toInt32(w), toInt32(h));
    }
    getInternalformatParameter(target, fmt, pname) {
      const r = this._call('get_internalformat_parameter', toUint32(target), toUint32(fmt), toUint32(pname));
      return r[1] === '1' ? makeInt32Array(unb64Bytes(r[2])) : null;
    }
    framebufferTextureLayer(target, att, tex, level, layer) {
      this._call('framebuffer_texture_layer', toUint32(target), toUint32(att), this._optIdOf(tex, WebGLTexture), toInt32(level), toInt32(layer));
    }
    blitFramebuffer(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1, mask, filter) {
      this._call('blit_framebuffer', toInt32(sx0), toInt32(sy0), toInt32(sx1), toInt32(sy1), toInt32(dx0), toInt32(dy0), toInt32(dx1), toInt32(dy1), toUint32(mask), toUint32(filter));
    }
    readBuffer(src) { this._call('read_buffer', toUint32(src)); }
    drawBuffers(bufs) { this._call('draw_buffers', b64Bytes(packTypedArray(Uint32Array, bufs))); }
    clearBufferfv(buf, db, vals, srcOff) { this._call('clear_bufferfv', toUint32(buf), toInt32(db), b64Bytes(packTypedArray(Float32Array, vals, srcOff))); }
    clearBufferiv(buf, db, vals, srcOff) { this._call('clear_bufferiv', toUint32(buf), toInt32(db), b64Bytes(packTypedArray(Int32Array, vals, srcOff))); }
    clearBufferuiv(buf, db, vals, srcOff) { this._call('clear_bufferuiv', toUint32(buf), toInt32(db), b64Bytes(packTypedArray(Uint32Array, vals, srcOff))); }
    clearBufferfi(buf, db, depth, stencil) { this._call('clear_bufferfi', toUint32(buf), toInt32(db), toFloat32Str(depth), toInt32(stencil)); }
    invalidateFramebuffer(target, atts) { this._call('invalidate_framebuffer', toUint32(target), b64Bytes(packTypedArray(Uint32Array, atts))); }
    invalidateSubFramebuffer(target, atts, x, y, w, h) {
      this._call('invalidate_sub_framebuffer', toUint32(target), b64Bytes(packTypedArray(Uint32Array, atts)), toInt32(x), toInt32(y), toInt32(w), toInt32(h));
    }
    drawArraysInstanced(mode, first, count, ic) { this._call('draw_arrays_instanced', toUint32(mode), toInt32(first), toInt32(count), toInt32(ic)); }
    drawElementsInstanced(mode, count, type, offset, ic) { this._call('draw_elements_instanced', toUint32(mode), toInt32(count), toUint32(type), toU64Str(offset), toInt32(ic)); }
    drawRangeElements(mode, start, end, count, type, offset) { this._call('draw_range_elements', toUint32(mode), toUint32(start), toUint32(end), toInt32(count), toUint32(type), toU64Str(offset)); }

    // ---- Queries, Sync, Transform Feedback ----
    createQuery() { return this._wrap('query', WebGLQuery, this._call('create_query')[1]); }
    deleteQuery(q) { this._call('delete_query', this._optIdOf(q, WebGLQuery)); }
    isQuery(q) { return this._call('is_query', this._optIdOf(q, WebGLQuery))[1] === '1'; }
    beginQuery(target, q) {
      const t = toUint32(target);
      const qid = this._reqIdOf(q, WebGLQuery);
      if (t === 0x88BF || t === 0x8E28) q._isTimerQuery = true;
      this._call('begin_query', t, qid);
    }
    endQuery(target) { this._call('end_query', toUint32(target)); }
    getQuery(target, pname) {
      const p = toUint32(pname);
      if (p === 0x8864) { // QUERY_COUNTER_BITS_EXT
        const r = this._call('get_query_counter_bits_ext', toUint32(target));
        return r[1] === '1' ? Number(r[2]) : null;
      }
      const h = Number(this._call('get_query', toUint32(target), p)[1]) >>> 0;
      return this._lookupWrap('query', h);
    }
    getQueryParameter(q, pname) {
      const p = toUint32(pname);
      const qid = this._reqIdOf(q, WebGLQuery);
      if (p === 0x8867) { // QUERY_RESULT_AVAILABLE
        const r = this._call('get_query_parameter', qid, p);
        return r[1] === '1' ? (Number(r[2]) !== 0) : null;
      }
      if (p === 0x8866 && q._isTimerQuery) { // Timer query 64-bit QUERY_RESULT
        const r = this._call('get_query_parameter_u64', qid, p);
        return r[1] === '1' ? Number(r[2]) : null;
      }
      const r = this._call('get_query_parameter', qid, p);
      return r[1] === '1' ? Number(r[2]) : null;
    }
    fenceSync(cond, flags) { return this._wrap('sync', WebGLSync, this._call('fence_sync', toUint32(cond), toUint32(flags))[1]); }
    deleteSync(s) { this._call('delete_sync', this._optIdOf(s, WebGLSync)); }
    isSync(s) { return this._call('is_sync', this._optIdOf(s, WebGLSync))[1] === '1'; }
    clientWaitSync(s, flags, timeout) {
      return Number(this._call('client_wait_sync', this._reqIdOf(s, WebGLSync), toUint32(flags), toU64Str(timeout))[1]) >>> 0;
    }
    waitSync(s, flags, timeout) {
      this._call('wait_sync', this._reqIdOf(s, WebGLSync), toUint32(flags), toU64Str(timeout));
    }
    getSyncParameter(s, pname) {
      const r = this._call('get_sync_parameter', this._reqIdOf(s, WebGLSync), toUint32(pname));
      return r[1] === '1' ? (Number(r[2]) >>> 0) : null;
    }
    createTransformFeedback() { return this._wrap('tfb', WebGLTransformFeedback, this._call('create_transform_feedback')[1]); }
    deleteTransformFeedback(tf) { this._call('delete_transform_feedback', this._optIdOf(tf, WebGLTransformFeedback)); }
    isTransformFeedback(tf) { return this._call('is_transform_feedback', this._optIdOf(tf, WebGLTransformFeedback))[1] === '1'; }
    bindTransformFeedback(target, tf) { this._call('bind_transform_feedback', toUint32(target), this._optIdOf(tf, WebGLTransformFeedback)); }
    beginTransformFeedback(mode) { this._call('begin_transform_feedback', toUint32(mode)); }
    endTransformFeedback() { this._call('end_transform_feedback'); }
    pauseTransformFeedback() { this._call('pause_transform_feedback'); }
    resumeTransformFeedback() { this._call('resume_transform_feedback'); }
    transformFeedbackVaryings(p, varyings, mode) {
      const list = Array.from(varyings || []);
      const b64s = list.map((s) => b64Str(s));
      this._call('transform_feedback_varyings', this._reqIdOf(p, WebGLProgram), toUint32(mode), list.length, ...b64s);
    }
    getTransformFeedbackVarying(p, idx) {
      const r = this._call('get_transform_feedback_varying', this._reqIdOf(p, WebGLProgram), toUint32(idx));
      if (r[1] !== '1') return null;
      return new WebGLActiveInfo(INTERNAL, unb64Str(r[4]), Number(r[2]), Number(r[3]) >>> 0);
    }
  }

  for (const [k, v] of Object.entries(WEBGL1_CONSTANTS)) {
    WebGLRenderingContext[k] = v;
    WebGLRenderingContext.prototype[k] = v;
  }
  for (const [k, v] of Object.entries(WEBGL2_CONSTANTS)) {
    WebGL2RenderingContext[k] = v;
    WebGL2RenderingContext.prototype[k] = v;
  }

  function createContextForCanvas(canvas, type, attrs) {
    if (type !== 'webgl' && type !== 'experimental-webgl' && type !== 'webgl2') return null;
    const version = type === 'webgl2' ? 2 : 1;
    const slot = slotAllocator.alloc();
    if (slot < 0) return null;
    const w = Math.max(1, Number(canvas.width) || 300);
    const h = Math.max(1, Number(canvas.height) || 150);
    const a = attrs || {};
    const alpha = a.alpha !== undefined ? (a.alpha ? 1 : 0) : 1;
    const depth = a.depth !== undefined ? (a.depth ? 1 : 0) : 1;
    const stencil = a.stencil !== undefined ? (a.stencil ? 1 : 0) : 0;
    const antialias = a.antialias !== undefined ? (a.antialias ? 1 : 0) : 1;
    const premult = a.premultipliedAlpha !== undefined ? (a.premultipliedAlpha ? 1 : 0) : 1;
    const preserve = a.preserveDrawingBuffer !== undefined ? (a.preserveDrawingBuffer ? 1 : 0) : 0;
    const caveat = a.failIfMajorPerformanceCaveat ? 1 : 0;
    const desync = a.desynchronized ? 1 : 0;
    const r = host.call(
      slot,
      'CREATE',
      w,
      h,
      backendMode,
      b64Str(ANGLE_LIB_DIR),
      alpha,
      depth,
      stencil,
      antialias,
      premult,
      preserve,
      caveat,
      desync,
      version,
    );
    if (r[0] !== 'OK') return null;
    return version === 2
      ? new WebGL2RenderingContext(INTERNAL, canvas, slot, 2, w, h)
      : new WebGLRenderingContext(INTERNAL, canvas, slot, 1, w, h);
  }

  return {
    WebGLObject,
    WebGLBuffer,
    WebGLFramebuffer,
    WebGLProgram,
    WebGLRenderbuffer,
    WebGLShader,
    WebGLTexture,
    WebGLUniformLocation,
    WebGLActiveInfo,
    WebGLShaderPrecisionFormat,
    WebGLQuery,
    WebGLSampler,
    WebGLSync,
    WebGLTransformFeedback,
    WebGLVertexArrayObject,
    WebGLRenderingContext,
    WebGL2RenderingContext,
    createContextForCanvas,
  };
}

// ---- Minimal Headless DOM & HTML Test Parser -------------------------------

function parseAttrs(attrStr) {
  const attrs = {};
  const re = /([a-zA-Z0-9_:-]+)\s*(?:=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+)))?/g;
  let m;
  while ((m = re.exec(attrStr)) !== null) {
    attrs[m[1].toLowerCase()] = m[2] ?? m[3] ?? m[4] ?? '';
  }
  return attrs;
}

function isJsScriptAttrs(attrs) {
  const t = (attrs.type || '').toLowerCase();
  const l = (attrs.language || '').toLowerCase();
  if (l && l !== 'javascript' && l !== 'text/javascript') return false;
  if (t && t !== 'text/javascript' && t !== 'application/javascript' && t !== 'module') return false;
  return true;
}

function parseHtmlTest(html) {
  // Strip HTML comments before scanning tags
  const clean = html.replace(/<!--[\s\S]*?-->/g, '');
  const titleMatch = clean.match(/<title[^>]*>([\s\S]*?)<\/title>/i);
  const title = titleMatch ? titleMatch[1].trim() : '';

  const bodyMatch = clean.match(/<body\b([^>]*)>/i);
  const bodyAttrs = bodyMatch ? parseAttrs(bodyMatch[1]) : {};

  const canvases = [];
  const canvasRe = /<canvas\b([^>]*)>/gi;
  let cm;
  while ((cm = canvasRe.exec(clean)) !== null) {
    canvases.push(parseAttrs(cm[1]));
  }

  const genericIds = [];
  const tagIdRe = /<([a-zA-Z][a-zA-Z0-9_-]*)\b([^>]*)>/g;
  let tm;
  while ((tm = tagIdRe.exec(clean)) !== null) {
    const tag = tm[1].toLowerCase();
    if (tag === 'canvas' || tag === 'script') continue;
    const attrs = parseAttrs(tm[2]);
    if (attrs.id) genericIds.push({ tag, attrs });
  }

  const scripts = [];
  const scriptRe = /<script\b([^>]*)>([\s\S]*?)<\/script>/gi;
  let sm;
  while ((sm = scriptRe.exec(clean)) !== null) {
    const attrs = parseAttrs(sm[1]);
    scripts.push({ attrs, content: sm[2] });
  }

  return { title, bodyAttrs, canvases, genericIds, scripts };
}

class DomElement {
  constructor(tagName, id = '') {
    this.tagName = tagName.toUpperCase();
    this.nodeName = this.tagName;
    this.id = id;
    this.children = [];
    this.childNodes = this.children;
    this.style = {};
    this.innerHTML = '';
    this.textContent = '';
    this.innerText = '';
    this.text = '';
    this.src = '';
    this.type = '';
    this.className = '';
    this.dataset = {};
    this._onAppendScript = null;
    this._classes = new Set();
    this.classList = {
      add: (...cs) => { for (const c of cs) this._classes.add(c); this.className = [...this._classes].join(' '); },
      remove: (...cs) => { for (const c of cs) this._classes.delete(c); this.className = [...this._classes].join(' '); },
      contains: (c) => this._classes.has(c),
      toggle: (c) => { if (this._classes.has(c)) { this._classes.delete(c); return false; } this._classes.add(c); return true; },
    };
    this.attributes = {};
    this._listeners = new Map();
  }
  get firstChild() { return this.children[0] || null; }
  appendChild(child) {
    child.parentNode = this;
    this.children.push(child);
    if (this._onAppendScript && child.tagName === 'SCRIPT') {
      this._onAppendScript(child);
    }
    return child;
  }
  insertBefore(newChild, refChild) {
    if (newChild.parentNode && newChild.parentNode !== this) {
      newChild.parentNode.removeChild(newChild);
    }
    const existing = this.children.indexOf(newChild);
    if (existing >= 0) this.children.splice(existing, 1);
    newChild.parentNode = this;
    if (refChild === null || refChild === undefined) {
      this.children.push(newChild);
    } else {
      const idx = this.children.indexOf(refChild);
      if (idx >= 0) this.children.splice(idx, 0, newChild);
      else this.children.push(newChild);
    }
    if (this._onAppendScript && newChild.tagName === 'SCRIPT') {
      this._onAppendScript(newChild);
    }
    return newChild;
  }
  replaceChild(newChild, oldChild) {
    const i = this.children.indexOf(oldChild);
    if (i >= 0) this.children[i] = newChild;
    else this.children.push(newChild);
    newChild.parentNode = this;
    return oldChild;
  }
  removeChild(child) {
    const i = this.children.indexOf(child);
    if (i >= 0) this.children.splice(i, 1);
    return child;
  }
  getAttribute(k) { return this.attributes[k.toLowerCase()] ?? null; }
  setAttribute(k, v) { this.attributes[k.toLowerCase()] = String(v); }
  addEventListener(ev, fn) {
    if (!this._listeners.has(ev)) this._listeners.set(ev, []);
    this._listeners.get(ev).push(fn);
  }
  removeEventListener(ev, fn) {
    const arr = this._listeners.get(ev);
    if (!arr) return;
    const i = arr.indexOf(fn);
    if (i >= 0) arr.splice(i, 1);
  }
  dispatchEvent(ev) {
    const arr = this._listeners.get(ev.type) || [];
    for (const fn of arr) fn.call(this, ev);
    return true;
  }
}

class CanvasRenderingContext2D {
  constructor(canvas) {
    this.canvas = canvas;
    this.fillStyle = '#000000';
    this._w = Math.max(0, Number(canvas.width) | 0);
    this._h = Math.max(0, Number(canvas.height) | 0);
    this._pixels = new Uint8Array(this._w * this._h * 4);
  }
  _resetPixels() {
    this._w = Math.max(0, Number(this.canvas.width) | 0);
    this._h = Math.max(0, Number(this.canvas.height) | 0);
    this._pixels = new Uint8Array(this._w * this._h * 4);
  }
  _ensureSize() {
    const w = Math.max(0, Number(this.canvas.width) | 0);
    const h = Math.max(0, Number(this.canvas.height) | 0);
    if (w !== this._w || h !== this._h) {
      this._w = w;
      this._h = h;
      this._pixels = new Uint8Array(w * h * 4);
    }
  }
  fillRect(x, y, w, h) {
    this._ensureSize();
    const [r, g, b, a] = parseCssColor(this.fillStyle);
    const x0 = Math.max(0, Math.floor(Number(x) || 0));
    const y0 = Math.max(0, Math.floor(Number(y) || 0));
    const x1 = Math.min(this._w, Math.floor((Number(x) || 0) + (Number(w) || 0)));
    const y1 = Math.min(this._h, Math.floor((Number(y) || 0) + (Number(h) || 0)));
    for (let py = y0; py < y1; py++) {
      let off = (py * this._w + x0) * 4;
      for (let px = x0; px < x1; px++) {
        this._pixels[off++] = r;
        this._pixels[off++] = g;
        this._pixels[off++] = b;
        this._pixels[off++] = a;
      }
    }
  }
  clearRect(x, y, w, h) {
    this._ensureSize();
    const x0 = Math.max(0, Math.floor(Number(x) || 0));
    const y0 = Math.max(0, Math.floor(Number(y) || 0));
    const x1 = Math.min(this._w, Math.floor((Number(x) || 0) + (Number(w) || 0)));
    const y1 = Math.min(this._h, Math.floor((Number(y) || 0) + (Number(h) || 0)));
    for (let py = y0; py < y1; py++) {
      let off = (py * this._w + x0) * 4;
      for (let px = x0; px < x1; px++) {
        this._pixels[off++] = 0;
        this._pixels[off++] = 0;
        this._pixels[off++] = 0;
        this._pixels[off++] = 0;
      }
    }
  }
  getImageData(x, y, w, h) {
    this._ensureSize();
    const sw = Math.max(0, Number(w) | 0);
    const sh = Math.max(0, Number(h) | 0);
    const sx = Number(x) | 0;
    const sy = Number(y) | 0;
    const data = new Uint8ClampedArray(sw * sh * 4);
    for (let py = 0; py < sh; py++) {
      const srcY = sy + py;
      if (srcY < 0 || srcY >= this._h) continue;
      for (let px = 0; px < sw; px++) {
        const srcX = sx + px;
        if (srcX < 0 || srcX >= this._w) continue;
        const sOff = (srcY * this._w + srcX) * 4;
        const dOff = (py * sw + px) * 4;
        data[dOff] = this._pixels[sOff];
        data[dOff + 1] = this._pixels[sOff + 1];
        data[dOff + 2] = this._pixels[sOff + 2];
        data[dOff + 3] = this._pixels[sOff + 3];
      }
    }
    return { width: sw, height: sh, data };
  }
  putImageData(imgData, dx, dy) {
    this._ensureSize();
    if (!imgData || !imgData.data) return;
    const ox = Number(dx) | 0;
    const oy = Number(dy) | 0;
    const sw = Number(imgData.width) | 0;
    const sh = Number(imgData.height) | 0;
    for (let py = 0; py < sh; py++) {
      const dstY = oy + py;
      if (dstY < 0 || dstY >= this._h) continue;
      for (let px = 0; px < sw; px++) {
        const dstX = ox + px;
        if (dstX < 0 || dstX >= this._w) continue;
        const sOff = (py * sw + px) * 4;
        const dOff = (dstY * this._w + dstX) * 4;
        this._pixels[dOff] = imgData.data[sOff];
        this._pixels[dOff + 1] = imgData.data[sOff + 1];
        this._pixels[dOff + 2] = imgData.data[sOff + 2];
        this._pixels[dOff + 3] = imgData.data[sOff + 3];
      }
    }
  }
}

class HTMLCanvasElement extends DomElement {
  constructor(id, w, h, ctxFactory) {
    super('canvas', id);
    this._width = Number(w) || 300;
    this._height = Number(h) || 150;
    this._ctx = null;
    this._ctxType = null;
    this._ctxFactory = ctxFactory;
  }
  get width() { return this._width; }
  set width(v) {
    this._width = Number(v) || 0;
    if (this._ctxType === '2d' && this._ctx) {
      this._ctx._resetPixels();
    } else if (this._ctx && this._width > 0 && this._height > 0) {
      this._ctx._resize(this._width, this._height);
    }
  }
  get height() { return this._height; }
  set height(v) {
    this._height = Number(v) || 0;
    if (this._ctxType === '2d' && this._ctx) {
      this._ctx._resetPixels();
    } else if (this._ctx && this._width > 0 && this._height > 0) {
      this._ctx._resize(this._width, this._height);
    }
  }
  get clientWidth() { return this._width; }
  get clientHeight() { return this._height; }
  getContext(type, attrs) {
    if (type === '2d') {
      if (this._ctx) return this._ctxType === '2d' ? this._ctx : null;
      this._ctx = new CanvasRenderingContext2D(this);
      this._ctxType = '2d';
      return this._ctx;
    }
    if (this._ctx) {
      if (this._ctxType === type || (this._ctxType === 'webgl' && type === 'experimental-webgl') || (this._ctxType === 'experimental-webgl' && type === 'webgl')) {
        return this._ctx;
      }
      return null;
    }
    const ctx = this._ctxFactory(this, type, attrs);
    if (ctx) {
      this._ctx = ctx;
      this._ctxType = type;
    }
    return ctx;
  }
}

// ---- Execute One Unmodified Khronos HTML Test ------------------------------

async function runSingleTest(relPath, host, options) {
  const fullPath = path.join(CTS_TESTS_DIR, relPath);
  const testDir = path.dirname(fullPath);
  const html = fs.readFileSync(fullPath, 'utf8');
  const parsed = parseHtmlTest(html);

  const usedSlots = [];
  const slotAllocator = {
    alloc() {
      for (let s = 0; s < 16; s++) {
        if (!usedSlots.includes(s)) {
          usedSlots.push(s);
          return s;
        }
      }
      // LRU eviction: destroy oldest slot so tests creating >16 sequential contexts succeed.
      const evicted = usedSlots.shift();
      try {
        host.call(evicted, 'DESTROY');
      } catch {
        // ignore
      }
      usedSlots.push(evicted);
      return evicted;
    },
  };

  function tickAllContexts() {
    for (const s of usedSlots) {
      try {
        host.call(s, 'TICK_EPOCH');
      } catch {
        // ignore
      }
    }
  }

  function endFrameAllContexts() {
    for (const s of usedSlots) {
      try {
        host.call(s, 'END_FRAME');
      } catch {
        // ignore
      }
    }
  }

  let passCount = 0;
  let failCount = 0;
  let skipCount = 0;
  let finished = false;
  const failures = [];
  const pendingTimers = new Set();
  const windowListeners = new Map();

  const elementsById = new Map();
  const allElements = [];

  const descEl = new DomElement('div', 'description');
  const consoleEl = new DomElement('div', 'console');
  const bodyEl = new DomElement('body');
  const headEl = new DomElement('head');
  allElements.push(headEl, bodyEl, descEl, consoleEl);
  bodyEl.appendChild(descEl);
  bodyEl.appendChild(consoleEl);
  elementsById.set('description', descEl);
  elementsById.set('console', consoleEl);

  let glClasses = null;

  function makeCanvas(id = '', w = 300, h = 150) {
    const c = new HTMLCanvasElement(id, w, h, (canvas, type, attrs) =>
      glClasses.createContextForCanvas(canvas, type, attrs),
    );
    allElements.push(c);
    if (id) elementsById.set(id, c);
    return c;
  }

  for (const ca of parsed.canvases) {
    const c = makeCanvas(ca.id || '', ca.width ? Number(ca.width) : 300, ca.height ? Number(ca.height) : 150);
    bodyEl.appendChild(c);
  }

  for (const g of parsed.genericIds) {
    if (!elementsById.has(g.attrs.id)) {
      const el = new DomElement(g.tag, g.attrs.id);
      allElements.push(el);
      elementsById.set(g.attrs.id, el);
      bodyEl.appendChild(el);
    }
  }

  // Register ALL <script> elements in DOM (with .src always a string + TextNode child)
  for (const sc of parsed.scripts) {
    const el = new DomElement('script', sc.attrs.id || '');
    el.type = sc.attrs.type || '';
    el.src = sc.attrs.src || '';
    el.text = sc.content;
    el.textContent = sc.content;
    el.innerHTML = sc.content;
    if (sc.content.length > 0) {
      el.appendChild({
        nodeType: 3,
        nodeName: '#text',
        textContent: sc.content,
        nodeValue: sc.content,
        data: sc.content,
        nextSibling: null,
      });
    }
    allElements.push(el);
    if (el.id) elementsById.set(el.id, el);
  }

  const documentObj = {
    title: parsed.title,
    body: bodyEl,
    head: headEl,
    documentElement: bodyEl,
    getElementById(id) { return elementsById.get(id) || null; },
    createElement(tag) {
      const lt = String(tag).toLowerCase();
      if (lt === 'canvas') return makeCanvas('', 300, 150);
      const el = new DomElement(lt);
      allElements.push(el);
      return el;
    },
    createTextNode(text) {
      const s = String(text);
      return { nodeType: 3, nodeName: '#text', textContent: s, nodeValue: s, data: s, nextSibling: null };
    },
    getElementsByTagName(tag) {
      const up = String(tag).toUpperCase();
      return allElements.filter((e) => up === '*' || e.tagName === up);
    },
    querySelector(sel) {
      if (sel.startsWith('#')) return elementsById.get(sel.slice(1)) || null;
      const up = sel.toUpperCase();
      return allElements.find((e) => e.tagName === up) || null;
    },
    querySelectorAll(sel) {
      if (sel.startsWith('#')) {
        const e = elementsById.get(sel.slice(1));
        return e ? [e] : [];
      }
      const up = sel.toUpperCase();
      return allElements.filter((e) => e.tagName === up);
    },
    addEventListener(ev, fn) {
      if (!windowListeners.has(ev)) windowListeners.set(ev, []);
      windowListeners.get(ev).push(fn);
    },
    removeEventListener() {},
  };

  class LocalXMLHttpRequest {
    constructor() {
      this.readyState = 0;
      this.status = 0;
      this.responseText = '';
      this.response = '';
      this.onreadystatechange = null;
      this.onload = null;
      this.onerror = null;
      this._url = '';
      this._async = true;
    }
    open(method, url, asyncFlag = true) {
      this._url = url;
      this._async = asyncFlag !== false;
      this.readyState = 1;
    }
    overrideMimeType() {}
    setRequestHeader() {}
    send() {
      const target = path.resolve(testDir, this._url.split('?')[0]);
      if (fs.existsSync(target) && fs.statSync(target).isFile()) {
        this.responseText = fs.readFileSync(target, 'utf8');
        this.response = this.responseText;
        this.status = 200;
      } else {
        this.status = 404;
      }
      this.readyState = 4;
      const fire = () => {
        if (this.onreadystatechange) this.onreadystatechange();
        if (this.status === 200 && this.onload) this.onload();
        if (this.status !== 200 && this.onerror) this.onerror();
      };
      if (this._async) {
        scheduleTimer(fire, 0);
      } else {
        fire();
      }
    }
  }

  let resolveWait = null;
  function maybeWake() {
    if (resolveWait && (finished || pendingTimers.size === 0)) {
      resolveWait();
    }
  }

  function scheduleTimer(fn, ms) {
    if (finished) return 0;
    const delay = Math.min(Math.max(0, Number(ms) || 0), 50);
    const id = setTimeout(() => {
      pendingTimers.delete(id);
      tickAllContexts();
      try {
        if (typeof fn === 'function') fn();
        else if (typeof fn === 'string') vm.runInContext(fn, sandbox);
      } catch (e) {
        failCount++;
        failures.push('Async error: ' + (e && e.stack ? e.stack.split('\n')[0] : String(e)));
      }
      maybeWake();
    }, delay);
    pendingTimers.add(id);
    return id;
  }

  const webglTestHarness = {
    reportResults(_url, success, msg, skipped) {
      if (skipped) {
        skipCount++;
        return;
      }
      if (success) {
        passCount++;
      } else {
        failCount++;
        if (failures.length < 50) failures.push(String(msg || 'FAIL'));
      }
    },
    notifyFinished() {
      finished = true;
      maybeWake();
    },
  };

  let vmGlobal = null;
  const sandbox = {
    console: {
      log() {},
      warn() {},
      error() {},
      assert(cond, ...rest) {
        if (!cond) {
          failCount++;
          failures.push('console.assert failed: ' + rest.map(String).join(' '));
        }
      },
    },
    document: documentObj,
    navigator: { userAgent: 'goose-webgl-cts/1.0' },
    screen: { width: 1920, height: 1080, availWidth: 1920, availHeight: 1080 },
    location: {
      href: 'http://localhost/' + relPath.replace(/\\/g, '/'),
      pathname: '/' + relPath.replace(/\\/g, '/'),
      search: '',
      hash: '',
      protocol: 'http:',
      host: 'localhost',
    },
    performance: { now: () => performance.now() },
    URL,
    URLSearchParams,
    TextEncoder,
    TextDecoder,
    atob,
    btoa,
    DOMException,
    Event,
    CustomEvent,
    queueMicrotask,
    XMLHttpRequest: LocalXMLHttpRequest,
    HTMLCanvasElement,
    setTimeout: (fn, ms) => scheduleTimer(fn, ms),
    clearTimeout: (id) => { clearTimeout(id); pendingTimers.delete(id); maybeWake(); },
    requestAnimationFrame: (fn) => scheduleTimer(() => {
      endFrameAllContexts();
      fn(performance.now());
    }, 0),
    cancelAnimationFrame: (id) => { clearTimeout(id); pendingTimers.delete(id); maybeWake(); },
    addEventListener(ev, fn) {
      if (!windowListeners.has(ev)) windowListeners.set(ev, []);
      windowListeners.get(ev).push(fn);
    },
    removeEventListener(ev, fn) {
      const arr = windowListeners.get(ev);
      if (!arr) return;
      const i = arr.indexOf(fn);
      if (i >= 0) arr.splice(i, 1);
    },
    postMessage(data) {
      scheduleTimer(() => {
        const fns = (windowListeners.get('message') || []).slice();
        const ev = {
          type: 'message',
          source: vmGlobal || sandbox,
          data,
          stopPropagation() {},
          preventDefault() {},
        };
        for (const fn of fns) fn(ev);
      }, 0);
    },
    webglTestHarness,
  };
  sandbox.window = sandbox;
  sandbox.self = sandbox;
  sandbox.top = sandbox;
  sandbox.parent = sandbox;
  sandbox.globalThis = sandbox;
  // HTML5 named access on Window: expose DOM elements by id as globals when unoccupied
  for (const [id, el] of elementsById.entries()) {
    if (id && !(id in sandbox)) {
      sandbox[id] = el;
    }
  }

  vm.createContext(sandbox);
  vmGlobal = vm.runInContext('this', sandbox);

  // Grab VM-realm typed array, Array, and TypeError constructors so instanceof/shouldBeType match!
  const realm = vm.runInContext(
    '({ Array, TypeError, Int8Array, Uint8Array, Uint8ClampedArray, Int16Array, Uint16Array, Int32Array, Uint32Array, Float32Array, Float64Array, BigInt64Array, BigUint64Array })',
    sandbox,
  );
  glClasses = createWebGLClasses(realm, host, slotAllocator, options.software ? 'software' : 'auto');
  Object.assign(sandbox, {
    WebGLObject: glClasses.WebGLObject,
    WebGLBuffer: glClasses.WebGLBuffer,
    WebGLFramebuffer: glClasses.WebGLFramebuffer,
    WebGLProgram: glClasses.WebGLProgram,
    WebGLRenderbuffer: glClasses.WebGLRenderbuffer,
    WebGLShader: glClasses.WebGLShader,
    WebGLTexture: glClasses.WebGLTexture,
    WebGLUniformLocation: glClasses.WebGLUniformLocation,
    WebGLActiveInfo: glClasses.WebGLActiveInfo,
    WebGLShaderPrecisionFormat: glClasses.WebGLShaderPrecisionFormat,
    WebGLQuery: glClasses.WebGLQuery,
    WebGLSampler: glClasses.WebGLSampler,
    WebGLSync: glClasses.WebGLSync,
    WebGLTransformFeedback: glClasses.WebGLTransformFeedback,
    WebGLVertexArrayObject: glClasses.WebGLVertexArrayObject,
    WebGLRenderingContext: glClasses.WebGLRenderingContext,
    WebGL2RenderingContext: glClasses.WebGL2RenderingContext,
  });

  const onAppendScript = (scriptEl) => {
    if (scriptEl.src) {
      const jsPath = path.resolve(testDir, scriptEl.src.split('?')[0]);
      scheduleTimer(() => {
        if (fs.existsSync(jsPath)) {
          const code = fs.readFileSync(jsPath, 'utf8');
          vm.runInContext(code, sandbox, { filename: jsPath });
        }
        if (typeof scriptEl.onload === 'function') scriptEl.onload();
      }, 0);
    } else if (scriptEl.text || scriptEl.textContent) {
      const code = scriptEl.text || scriptEl.textContent;
      scheduleTimer(() => {
        vm.runInContext(code, sandbox, { filename: fullPath });
      }, 0);
    }
  };
  bodyEl._onAppendScript = onAppendScript;
  headEl._onAppendScript = onAppendScript;

  const rejectionHandler = (reason) => {
    failCount++;
    failures.push('UNHANDLED REJECTION: ' + (reason && reason.stack ? reason.stack.split('\n')[0] : String(reason)));
    finished = true;
    maybeWake();
  };
  process.on('unhandledRejection', rejectionHandler);

  const t0 = performance.now();
  let runtimeError = null;
  try {
    for (const sc of parsed.scripts) {
      if (!isJsScriptAttrs(sc.attrs)) continue;
      if (sc.attrs.src) {
        const jsPath = path.resolve(testDir, sc.attrs.src.split('?')[0]);
        if (!fs.existsSync(jsPath)) {
          throw new Error('Missing script: ' + sc.attrs.src + ' -> ' + jsPath);
        }
        const code = fs.readFileSync(jsPath, 'utf8');
        vm.runInContext(code, sandbox, { filename: jsPath });
      } else if (sc.content.trim().length > 0) {
        vm.runInContext(sc.content, sandbox, { filename: fullPath });
      }
    }

    // Trigger DOMContentLoaded / load / <body onload="..."> handlers
    for (const evName of ['DOMContentLoaded', 'load']) {
      const fns = (windowListeners.get(evName) || []).slice();
      for (const fn of fns) fn({ type: evName });
    }
    if (parsed.bodyAttrs.onload) {
      vm.runInContext(parsed.bodyAttrs.onload, sandbox, { filename: fullPath + '#onload' });
    }
    if (typeof sandbox.onload === 'function') {
      sandbox.onload({ type: 'load' });
    }

    // Wait for async tests (Promises / setTimeout / postMessage) to finish or go idle
    if (!finished) {
      await new Promise((resolve) => {
        let idleTimer = null;
        const guardTimer = setTimeout(() => {
          if (idleTimer) clearTimeout(idleTimer);
          resolveWait = null;
          if (!finished) {
            failCount++;
            failures.push(`TIMEOUT: test did not finish within ${options.timeout}ms`);
          }
          resolve();
        }, options.timeout);
        const checkDone = () => {
          if (finished) {
            if (idleTimer) clearTimeout(idleTimer);
            clearTimeout(guardTimer);
            resolveWait = null;
            resolve();
            return;
          }
          if (pendingTimers.size === 0) {
            if (idleTimer) clearTimeout(idleTimer);
            idleTimer = setTimeout(() => {
              if (finished || pendingTimers.size === 0) {
                clearTimeout(guardTimer);
                resolveWait = null;
                resolve();
              }
            }, 25);
          }
        };
        resolveWait = checkDone;
        checkDone();
      });
    }
  } catch (e) {
    runtimeError = e && e.stack ? e.stack.split('\n').slice(0, 2).join(' | ') : String(e);
    failCount++;
    failures.push('EXCEPTION: ' + runtimeError);
  } finally {
    process.off('unhandledRejection', rejectionHandler);
    for (const id of pendingTimers) clearTimeout(id);
    pendingTimers.clear();
    for (const s of usedSlots) {
      try {
        host.call(s, 'DESTROY');
      } catch {
        // ignore
      }
    }
  }

  const ms = performance.now() - t0;
  return {
    path: relPath,
    pass: passCount,
    fail: failCount,
    skip: skipCount,
    finished,
    ms,
    failures,
    ok: failCount === 0 && (passCount > 0 || skipCount > 0 || finished),
  };
}

// ---- Test Discovery & CLI --------------------------------------------------

function walkHtmlFiles(dir, baseDir, out) {
  if (!fs.existsSync(dir)) return;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === 'manual' || entry.name === 'more') continue;
      walkHtmlFiles(full, baseDir, out);
    } else if (entry.isFile() && entry.name.endsWith('.html')) {
      out.push(path.relative(baseDir, full).replace(/\\/g, '/'));
    }
  }
}

function parseCli(argv) {
  const opts = {
    webgl1: false,
    webgl2: false,
    all: false,
    filter: '',
    verbose: false,
    software: false,
    failOnSkip: false,
    timeout: 300000,
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--webgl1') opts.webgl1 = true;
    else if (a === '--webgl2') opts.webgl2 = true;
    else if (a === '--all') opts.all = true;
    else if (a === '--verbose' || a === '-v') opts.verbose = true;
    else if (a === '--software') opts.software = true;
    else if (a === '--fail-on-skip') opts.failOnSkip = true;
    else if (a === '--filter' && i + 1 < argv.length) opts.filter = argv[++i];
    else if (a === '--timeout' && i + 1 < argv.length) opts.timeout = Number(argv[++i]) || 300000;
    else if (!a.startsWith('-')) opts.filter = a;
  }
  return opts;
}

function selectTests(opts) {
  const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
  let list = [];
  if (opts.all) {
    if (!opts.webgl2) walkHtmlFiles(path.join(CTS_TESTS_DIR, 'conformance'), CTS_TESTS_DIR, list);
    if (!opts.webgl1) walkHtmlFiles(path.join(CTS_TESTS_DIR, 'conformance2'), CTS_TESTS_DIR, list);
    list.sort();
  } else {
    if (!opts.webgl2) list.push(...manifest.webgl1);
    if (!opts.webgl1) list.push(...manifest.webgl2);
  }

  if (opts.filter) {
    const fl = opts.filter.toLowerCase();
    let matched = list.filter((p) => p.toLowerCase().includes(fl));
    if (matched.length === 0 && !opts.all) {
      // Allow running any test from vendor/webgl-cts/sdk/tests/ via filter
      const discovered = [];
      if (!opts.webgl2) walkHtmlFiles(path.join(CTS_TESTS_DIR, 'conformance'), CTS_TESTS_DIR, discovered);
      if (!opts.webgl1) walkHtmlFiles(path.join(CTS_TESTS_DIR, 'conformance2'), CTS_TESTS_DIR, discovered);
      discovered.sort();
      matched = discovered.filter((p) => p.toLowerCase().includes(fl));
    }
    list = matched;
  }

  return list.filter((p) => fs.existsSync(path.join(CTS_TESTS_DIR, p)));
}

async function main() {
  const opts = parseCli(process.argv.slice(2));
  ensureKhronosCts();
  ensureHostBinary();

  const tests = selectTests(opts);
  if (tests.length === 0) {
    console.error('[cts] No matching Khronos CTS tests found.');
    process.exit(1);
  }

  const host = new SyncHostBridge(HOST_BIN);
  // Probe backend info for banner
  const probe = host.call(0, 'CREATE', 32, 32, opts.software ? 'software' : 'auto', b64Str(ANGLE_LIB_DIR));
  const activeBackend = probe[0] === 'OK' ? probe[1] : 'UNKNOWN';
  const renResp = host.call(0, 'get_parameter_str', 0x1F01);
  const renderer = renResp[1] === '1' ? unb64Str(renResp[2]) : '<unknown>';
  host.call(0, 'DESTROY');

  console.log('==============================================================================');
  console.log(`goose-webgl Khronos WebGL CTS Runner (${tests.length} tests)`);
  console.log(`Backend:  ${activeBackend}`);
  console.log(`Renderer: ${renderer}`);
  console.log('==============================================================================');

  const results = [];
  let totalPassChecks = 0;
  let totalFailChecks = 0;
  let totalSkipChecks = 0;
  let filesPassed = 0;
  let filesSkipped = 0;
  let filesWithSkips = 0;
  let filesFailed = 0;
  const suiteStart = performance.now();

  for (const relPath of tests) {
    await host.ensureAlive();
    const res = await runSingleTest(relPath, host, opts);
    results.push(res);
    totalPassChecks += res.pass;
    totalFailChecks += res.fail;
    totalSkipChecks += res.skip;
    const allSkipped = res.fail === 0 && res.pass === 0 && res.skip > 0;
    if (res.skip > 0) filesWithSkips++;
    if (!res.ok) filesFailed++;
    else if (allSkipped) filesSkipped++;
    else filesPassed++;

    const tag = !res.ok ? 'FAIL' : (allSkipped ? 'SKIP' : 'PASS');
    const skipPart = res.skip > 0 ? ` / SKIP ${String(res.skip).padStart(3)}` : '';
    const counts = `PASS ${String(res.pass).padStart(4)} / FAIL ${String(res.fail).padStart(3)}${skipPart}`;
    const msStr = `${res.ms.toFixed(0).padStart(5)}ms`;
    console.log(`[${tag}] ${counts} (${msStr})  ${res.path}`);
    if (!res.ok && opts.verbose) {
      for (const f of res.failures.slice(0, 12)) {
        console.log(`       -> ${f}`);
      }
      if (res.failures.length > 12) {
        console.log(`       -> ... (+${res.failures.length - 12} more failures)`);
      }
    }
  }

  await host.close();

  const totalSec = ((performance.now() - suiteStart) / 1000).toFixed(2);
  console.log('==============================================================================');
  console.log(`Files:      ${filesPassed} passed, ${filesSkipped} all-skipped, ${filesFailed} failed, ${tests.length} total (${totalSec}s)`);
  console.log(`Sub-checks: PASS ${totalPassChecks} / FAIL ${totalFailChecks} / SKIP ${totalSkipChecks}`);
  console.log('==============================================================================');

  if (totalSkipChecks > 0) {
    const skippedFilesList = results.filter((r) => r.skip > 0);
    console.log(`\nSkipped sub-check summary (${totalSkipChecks} skipped across ${filesWithSkips} file(s)):`);
    for (const r of skippedFilesList) {
      console.log(`  - ${r.path} (PASS ${r.pass} / FAIL ${r.fail} / SKIP ${r.skip})`);
    }
  }

  if (filesFailed > 0 && !opts.verbose) {
    console.log('\nFailing test summary (re-run with --verbose for full details):');
    for (const r of results) {
      if (!r.ok) {
        const first = r.failures[0] || 'no checks reported';
        console.log(`  - ${r.path} (PASS ${r.pass} / FAIL ${r.fail}): ${first}`);
      }
    }
  }

  if (filesFailed > 0) {
    process.exit(1);
  }
  if (opts.failOnSkip && (totalSkipChecks > 0 || filesSkipped > 0)) {
    console.error(`[cts] Failing due to --fail-on-skip (${totalSkipChecks} sub-check(s) skipped across ${filesWithSkips} file(s)).`);
    process.exit(1);
  }
  if (totalSkipChecks > 0) {
    console.warn(`[cts] WARNING: ${totalSkipChecks} sub-check(s) skipped across ${filesWithSkips} file(s); pass --fail-on-skip to fail on skips.`);
  }
  process.exit(0);
}

main().catch((err) => {
  console.error('[cts] Fatal error:', err);
  process.exit(2);
});
