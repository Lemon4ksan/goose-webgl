// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Khronos WebGL 1.0 and WebGL 2.0 (OpenGL ES 2.0 / 3.0) numeric constants.
namespace webgl;

// ---- ClearBufferMask (WebGL 1.0 §5.14) -------------------------------------

const GL_DEPTH_BUFFER_BIT:   u32 = 0x00000100;
const GL_STENCIL_BUFFER_BIT: u32 = 0x00000400;
const GL_COLOR_BUFFER_BIT:   u32 = 0x00004000;

// ---- Boolean & Sentinels ---------------------------------------------------

const GL_FALSE:           u32 = 0;
const GL_TRUE:            u32 = 1;
const GL_NONE:            u32 = 0;
const GL_INVALID_INDEX:   u32 = 0xFFFFFFFF;
const GL_TIMEOUT_IGNORED: u64 = 0xFFFFFFFFFFFFFFFF;

// ---- BeginMode / Primitive Draw Modes (WebGL 1.0 §5.14) --------------------

const GL_POINTS:         u32 = 0x0000;
const GL_LINES:          u32 = 0x0001;
const GL_LINE_LOOP:      u32 = 0x0002;
const GL_LINE_STRIP:     u32 = 0x0003;
const GL_TRIANGLES:      u32 = 0x0004;
const GL_TRIANGLE_STRIP: u32 = 0x0005;
const GL_TRIANGLE_FAN:   u32 = 0x0006;

// ---- Blending Factors & Equations (WebGL 1.0 / 2.0) ------------------------

const GL_ZERO:                     u32 = 0;
const GL_ONE:                      u32 = 1;
const GL_SRC_COLOR:                u32 = 0x0300;
const GL_ONE_MINUS_SRC_COLOR:      u32 = 0x0301;
const GL_SRC_ALPHA:                u32 = 0x0302;
const GL_ONE_MINUS_SRC_ALPHA:      u32 = 0x0303;
const GL_DST_ALPHA:                u32 = 0x0304;
const GL_ONE_MINUS_DST_ALPHA:      u32 = 0x0305;
const GL_DST_COLOR:                u32 = 0x0306;
const GL_ONE_MINUS_DST_COLOR:      u32 = 0x0307;
const GL_SRC_ALPHA_SATURATE:       u32 = 0x0308;
const GL_FUNC_ADD:                 u32 = 0x8006;
const GL_BLEND_EQUATION:           u32 = 0x8009;
const GL_BLEND_EQUATION_RGB:       u32 = 0x8009;
const GL_BLEND_EQUATION_ALPHA:     u32 = 0x883D;
const GL_FUNC_SUBTRACT:            u32 = 0x800A;
const GL_FUNC_REVERSE_SUBTRACT:    u32 = 0x800B;
const GL_MIN:                      u32 = 0x8007;
const GL_MAX:                      u32 = 0x8008;
const GL_BLEND_DST_RGB:            u32 = 0x80C8;
const GL_BLEND_SRC_RGB:            u32 = 0x80C9;
const GL_BLEND_DST_ALPHA:          u32 = 0x80CA;
const GL_BLEND_SRC_ALPHA:          u32 = 0x80CB;
const GL_CONSTANT_COLOR:           u32 = 0x8001;
const GL_ONE_MINUS_CONSTANT_COLOR: u32 = 0x8002;
const GL_CONSTANT_ALPHA:           u32 = 0x8003;
const GL_ONE_MINUS_CONSTANT_ALPHA: u32 = 0x8004;
const GL_BLEND_COLOR:              u32 = 0x8005;

// ---- Buffer Targets, Usage & Parameters (WebGL 1.0 / 2.0) ------------------

const GL_ARRAY_BUFFER:              u32 = 0x8892;
const GL_ELEMENT_ARRAY_BUFFER:      u32 = 0x8893;
const GL_PIXEL_PACK_BUFFER:         u32 = 0x88EB;
const GL_PIXEL_UNPACK_BUFFER:       u32 = 0x88EC;
const GL_UNIFORM_BUFFER:            u32 = 0x8A11;
const GL_TRANSFORM_FEEDBACK_BUFFER: u32 = 0x8C8E;
const GL_COPY_READ_BUFFER:          u32 = 0x8F36;
const GL_COPY_WRITE_BUFFER:         u32 = 0x8F37;

const GL_STREAM_DRAW:  u32 = 0x88E0;
const GL_STREAM_READ:  u32 = 0x88E1;
const GL_STREAM_COPY:  u32 = 0x88E2;
const GL_STATIC_DRAW:  u32 = 0x88E4;
const GL_STATIC_READ:  u32 = 0x88E5;
const GL_STATIC_COPY:  u32 = 0x88E6;
const GL_DYNAMIC_DRAW: u32 = 0x88E8;
const GL_DYNAMIC_READ: u32 = 0x88E9;
const GL_DYNAMIC_COPY: u32 = 0x88EA;

const GL_BUFFER_SIZE:  u32 = 0x8764;
const GL_BUFFER_USAGE: u32 = 0x8765;

const GL_PIXEL_PACK_BUFFER_BINDING:         u32 = 0x88ED;
const GL_PIXEL_UNPACK_BUFFER_BINDING:       u32 = 0x88EF;
const GL_COPY_READ_BUFFER_BINDING:          u32 = 0x8F36;
const GL_COPY_WRITE_BUFFER_BINDING:         u32 = 0x8F37;
const GL_UNIFORM_BUFFER_BINDING:            u32 = 0x8A28;
const GL_UNIFORM_BUFFER_START:              u32 = 0x8A29;
const GL_UNIFORM_BUFFER_SIZE:               u32 = 0x8A2A;
const GL_TRANSFORM_FEEDBACK_BUFFER_START:   u32 = 0x8C84;
const GL_TRANSFORM_FEEDBACK_BUFFER_SIZE:    u32 = 0x8C85;
const GL_TRANSFORM_FEEDBACK_BUFFER_BINDING: u32 = 0x8C8F;

// ---- Cull Face, Front Face & Enable Caps -----------------------------------

const GL_FRONT:          u32 = 0x0404;
const GL_BACK:           u32 = 0x0405;
const GL_FRONT_AND_BACK: u32 = 0x0408;

const GL_CW:  u32 = 0x0900;
const GL_CCW: u32 = 0x0901;

const GL_CULL_FACE:                     u32 = 0x0B44;
const GL_DEPTH_TEST:                    u32 = 0x0B71;
const GL_STENCIL_TEST:                  u32 = 0x0B90;
const GL_DITHER:                        u32 = 0x0BD0;
const GL_BLEND:                         u32 = 0x0BE2;
const GL_SCISSOR_TEST:                  u32 = 0x0C11;
const GL_POLYGON_OFFSET_FILL:           u32 = 0x8037;
const GL_SAMPLE_ALPHA_TO_COVERAGE:      u32 = 0x809E;
const GL_SAMPLE_COVERAGE:               u32 = 0x80A0;
const GL_RASTERIZER_DISCARD:            u32 = 0x8C89;
const GL_PRIMITIVE_RESTART_FIXED_INDEX: u32 = 0x8D69;

// ---- Error Codes (WebGL 1.0 §5.14.1) ---------------------------------------

const GL_NO_ERROR:                      u32 = 0x0000;
const GL_INVALID_ENUM:                  u32 = 0x0500;
const GL_INVALID_VALUE:                 u32 = 0x0501;
const GL_INVALID_OPERATION:             u32 = 0x0502;
const GL_OUT_OF_MEMORY:                 u32 = 0x0505;
const GL_INVALID_FRAMEBUFFER_OPERATION: u32 = 0x0506;
const GL_CONTEXT_LOST_WEBGL:            u32 = 0x9242;

// ---- Depth & Stencil Functions & Operations --------------------------------

const GL_NEVER:    u32 = 0x0200;
const GL_LESS:     u32 = 0x0201;
const GL_EQUAL:    u32 = 0x0202;
const GL_LEQUAL:   u32 = 0x0203;
const GL_GREATER:  u32 = 0x0204;
const GL_NOTEQUAL: u32 = 0x0205;
const GL_GEQUAL:   u32 = 0x0206;
const GL_ALWAYS:   u32 = 0x0207;

const GL_KEEP:      u32 = 0x1E00;
const GL_REPLACE:   u32 = 0x1E01;
const GL_INCR:      u32 = 0x1E02;
const GL_DECR:      u32 = 0x1E03;
const GL_INVERT:    u32 = 0x150A;
const GL_INCR_WRAP: u32 = 0x8507;
const GL_DECR_WRAP: u32 = 0x8508;

// ---- Data Types (WebGL 1.0 / 2.0) ------------------------------------------

const GL_BYTE:                           u32 = 0x1400;
const GL_UNSIGNED_BYTE:                  u32 = 0x1401;
const GL_SHORT:                          u32 = 0x1402;
const GL_UNSIGNED_SHORT:                 u32 = 0x1403;
const GL_INT:                            u32 = 0x1404;
const GL_UNSIGNED_INT:                   u32 = 0x1405;
const GL_FLOAT:                          u32 = 0x1406;
const GL_HALF_FLOAT:                     u32 = 0x140B;
const GL_FIXED:                          u32 = 0x140C;
const GL_UNSIGNED_SHORT_4_4_4_4:         u32 = 0x8033;
const GL_UNSIGNED_SHORT_5_5_5_1:         u32 = 0x8034;
const GL_UNSIGNED_SHORT_5_6_5:           u32 = 0x8363;
const GL_UNSIGNED_INT_2_10_10_10_REV:    u32 = 0x8368;
const GL_INT_2_10_10_10_REV:             u32 = 0x8D9F;
const GL_UNSIGNED_INT_24_8:              u32 = 0x84FA;
const GL_UNSIGNED_INT_10F_11F_11F_REV:   u32 = 0x8C3B;
const GL_UNSIGNED_INT_5_9_9_9_REV:       u32 = 0x8C3E;
const GL_FLOAT_32_UNSIGNED_INT_24_8_REV: u32 = 0x8DAD;

// ---- Pixel Formats & Internal Formats (WebGL 1.0 / 2.0) --------------------

const GL_STENCIL_INDEX:   u32 = 0x1901;
const GL_DEPTH_COMPONENT: u32 = 0x1902;
const GL_RED:             u32 = 0x1903;
const GL_ALPHA:           u32 = 0x1906;
const GL_RGB:             u32 = 0x1907;
const GL_RGBA:            u32 = 0x1908;
const GL_LUMINANCE:       u32 = 0x1909;
const GL_LUMINANCE_ALPHA: u32 = 0x190A;
const GL_RG:              u32 = 0x8227;
const GL_RG_INTEGER:      u32 = 0x8228;
const GL_DEPTH_STENCIL:   u32 = 0x84F9;
const GL_RED_INTEGER:     u32 = 0x8D94;
const GL_RGB_INTEGER:     u32 = 0x8D98;
const GL_RGBA_INTEGER:    u32 = 0x8D99;

const GL_R8:                 u32 = 0x8229;
const GL_RG8:                u32 = 0x822B;
const GL_R16F:               u32 = 0x822D;
const GL_R32F:               u32 = 0x822E;
const GL_RG16F:              u32 = 0x822F;
const GL_RG32F:              u32 = 0x8230;
const GL_R8I:                u32 = 0x8231;
const GL_R8UI:               u32 = 0x8232;
const GL_R16I:               u32 = 0x8233;
const GL_R16UI:              u32 = 0x8234;
const GL_R32I:               u32 = 0x8235;
const GL_R32UI:              u32 = 0x8236;
const GL_RG8I:               u32 = 0x8237;
const GL_RG8UI:              u32 = 0x8238;
const GL_RG16I:              u32 = 0x8239;
const GL_RG16UI:             u32 = 0x823A;
const GL_RG32I:              u32 = 0x823B;
const GL_RG32UI:             u32 = 0x823C;
const GL_RGB8:               u32 = 0x8051;
const GL_RGBA4:              u32 = 0x8056;
const GL_RGB5_A1:            u32 = 0x8057;
const GL_RGBA8:              u32 = 0x8058;
const GL_RGB10_A2:           u32 = 0x8059;
const GL_RGB565:             u32 = 0x8D62;
const GL_SRGB:               u32 = 0x8C40;
const GL_SRGB8:              u32 = 0x8C41;
const GL_SRGB_ALPHA:         u32 = 0x8C42;
const GL_SRGB8_ALPHA8:       u32 = 0x8C43;
const GL_RGBA32F:            u32 = 0x8814;
const GL_RGB32F:             u32 = 0x8815;
const GL_RGBA16F:            u32 = 0x881A;
const GL_RGB16F:             u32 = 0x881B;
const GL_R11F_G11F_B10F:     u32 = 0x8C3A;
const GL_RGB9_E5:            u32 = 0x8C3D;
const GL_RGBA32UI:           u32 = 0x8D70;
const GL_RGB32UI:            u32 = 0x8D71;
const GL_RGBA16UI:           u32 = 0x8D76;
const GL_RGB16UI:            u32 = 0x8D77;
const GL_RGBA8UI:            u32 = 0x8D7C;
const GL_RGB8UI:             u32 = 0x8D7D;
const GL_RGBA32I:            u32 = 0x8D82;
const GL_RGB32I:             u32 = 0x8D83;
const GL_RGBA16I:            u32 = 0x8D88;
const GL_RGB16I:             u32 = 0x8D89;
const GL_RGBA8I:             u32 = 0x8D8E;
const GL_RGB8I:              u32 = 0x8D8F;
const GL_R8_SNORM:           u32 = 0x8F94;
const GL_RG8_SNORM:          u32 = 0x8F95;
const GL_RGB8_SNORM:         u32 = 0x8F96;
const GL_RGBA8_SNORM:        u32 = 0x8F97;
const GL_RGB10_A2UI:         u32 = 0x906F;
const GL_DEPTH_COMPONENT16:  u32 = 0x81A5;
const GL_DEPTH_COMPONENT24:  u32 = 0x81A6;
const GL_DEPTH_COMPONENT32F: u32 = 0x8CAC;
const GL_DEPTH24_STENCIL8:   u32 = 0x88F0;
const GL_DEPTH32F_STENCIL8:  u32 = 0x8CAD;
const GL_STENCIL_INDEX8:     u32 = 0x8D48;

// ---- Compressed Texture Formats (WebGL 2.0 ETC2/EAC & Extensions) ----------

const GL_COMPRESSED_R11_EAC:                        u32 = 0x9270;
const GL_COMPRESSED_SIGNED_R11_EAC:                 u32 = 0x9271;
const GL_COMPRESSED_RG11_EAC:                       u32 = 0x9272;
const GL_COMPRESSED_SIGNED_RG11_EAC:                u32 = 0x9273;
const GL_COMPRESSED_RGB8_ETC2:                      u32 = 0x9274;
const GL_COMPRESSED_SRGB8_ETC2:                     u32 = 0x9275;
const GL_COMPRESSED_RGB8_PUNCHTHROUGH_ALPHA1_ETC2:  u32 = 0x9276;
const GL_COMPRESSED_SRGB8_PUNCHTHROUGH_ALPHA1_ETC2: u32 = 0x9277;
const GL_COMPRESSED_RGBA8_ETC2_EAC:                 u32 = 0x9278;
const GL_COMPRESSED_SRGB8_ALPHA8_ETC2_EAC:          u32 = 0x9279;

const GL_COMPRESSED_RGB_S3TC_DXT1_EXT:           u32 = 0x83F0;
const GL_COMPRESSED_RGBA_S3TC_DXT1_EXT:          u32 = 0x83F1;
const GL_COMPRESSED_RGBA_S3TC_DXT3_EXT:          u32 = 0x83F2;
const GL_COMPRESSED_RGBA_S3TC_DXT5_EXT:          u32 = 0x83F3;
const GL_COMPRESSED_RGB_ETC1_WEBGL:              u32 = 0x8D64;
const GL_COMPRESSED_RED_RGTC1_EXT:               u32 = 0x8DBB;
const GL_COMPRESSED_SIGNED_RED_RGTC1_EXT:        u32 = 0x8DBC;
const GL_COMPRESSED_RED_GREEN_RGTC2_EXT:         u32 = 0x8DBD;
const GL_COMPRESSED_SIGNED_RED_GREEN_RGTC2_EXT:  u32 = 0x8DBE;
const GL_COMPRESSED_RGBA_BPTC_UNORM_EXT:         u32 = 0x8E8C;
const GL_COMPRESSED_SRGB_ALPHA_BPTC_UNORM_EXT:   u32 = 0x8E8D;
const GL_COMPRESSED_RGB_BPTC_SIGNED_FLOAT_EXT:   u32 = 0x8E8E;
const GL_COMPRESSED_RGB_BPTC_UNSIGNED_FLOAT_EXT: u32 = 0x8E8F;
const GL_COMPRESSED_RGBA_ASTC_4X4_KHR:           u32 = 0x93B0;
const GL_COMPRESSED_SRGB8_ALPHA8_ASTC_4X4_KHR:   u32 = 0x93D0;

// ---- Pixel Store Parameters ------------------------------------------------

const GL_UNPACK_ROW_LENGTH:                  u32 = 0x0CF2;
const GL_UNPACK_SKIP_ROWS:                   u32 = 0x0CF3;
const GL_UNPACK_SKIP_PIXELS:                 u32 = 0x0CF4;
const GL_UNPACK_ALIGNMENT:                   u32 = 0x0CF5;
const GL_PACK_ROW_LENGTH:                    u32 = 0x0D02;
const GL_PACK_SKIP_ROWS:                     u32 = 0x0D03;
const GL_PACK_SKIP_PIXELS:                   u32 = 0x0D04;
const GL_PACK_ALIGNMENT:                     u32 = 0x0D05;
const GL_UNPACK_SKIP_IMAGES:                 u32 = 0x806D;
const GL_UNPACK_IMAGE_HEIGHT:                u32 = 0x806E;
const GL_UNPACK_FLIP_Y_WEBGL:                u32 = 0x9240;
const GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL:     u32 = 0x9241;
const GL_UNPACK_COLORSPACE_CONVERSION_WEBGL: u32 = 0x9243;
const GL_BROWSER_DEFAULT_WEBGL:              u32 = 0x9244;

// ---- Textures, Units, Filters & Wrap Modes ---------------------------------

const GL_TEXTURE:                     u32 = 0x1702;
const GL_TEXTURE_2D:                  u32 = 0x0DE1;
const GL_TEXTURE_3D:                  u32 = 0x806F;
const GL_TEXTURE_CUBE_MAP:            u32 = 0x8513;
const GL_TEXTURE_CUBE_MAP_POSITIVE_X: u32 = 0x8515;
const GL_TEXTURE_CUBE_MAP_NEGATIVE_X: u32 = 0x8516;
const GL_TEXTURE_CUBE_MAP_POSITIVE_Y: u32 = 0x8517;
const GL_TEXTURE_CUBE_MAP_NEGATIVE_Y: u32 = 0x8518;
const GL_TEXTURE_CUBE_MAP_POSITIVE_Z: u32 = 0x8519;
const GL_TEXTURE_CUBE_MAP_NEGATIVE_Z: u32 = 0x851A;
const GL_TEXTURE_2D_ARRAY:            u32 = 0x8C1A;

const GL_TEXTURE0:  u32 = 0x84C0;
const GL_TEXTURE1:  u32 = 0x84C1;
const GL_TEXTURE2:  u32 = 0x84C2;
const GL_TEXTURE3:  u32 = 0x84C3;
const GL_TEXTURE4:  u32 = 0x84C4;
const GL_TEXTURE5:  u32 = 0x84C5;
const GL_TEXTURE6:  u32 = 0x84C6;
const GL_TEXTURE7:  u32 = 0x84C7;
const GL_TEXTURE8:  u32 = 0x84C8;
const GL_TEXTURE9:  u32 = 0x84C9;
const GL_TEXTURE10: u32 = 0x84CA;
const GL_TEXTURE11: u32 = 0x84CB;
const GL_TEXTURE12: u32 = 0x84CC;
const GL_TEXTURE13: u32 = 0x84CD;
const GL_TEXTURE14: u32 = 0x84CE;
const GL_TEXTURE15: u32 = 0x84CF;
const GL_TEXTURE16: u32 = 0x84D0;
const GL_TEXTURE17: u32 = 0x84D1;
const GL_TEXTURE18: u32 = 0x84D2;
const GL_TEXTURE19: u32 = 0x84D3;
const GL_TEXTURE20: u32 = 0x84D4;
const GL_TEXTURE21: u32 = 0x84D5;
const GL_TEXTURE22: u32 = 0x84D6;
const GL_TEXTURE23: u32 = 0x84D7;
const GL_TEXTURE24: u32 = 0x84D8;
const GL_TEXTURE25: u32 = 0x84D9;
const GL_TEXTURE26: u32 = 0x84DA;
const GL_TEXTURE27: u32 = 0x84DB;
const GL_TEXTURE28: u32 = 0x84DC;
const GL_TEXTURE29: u32 = 0x84DD;
const GL_TEXTURE30: u32 = 0x84DE;
const GL_TEXTURE31: u32 = 0x84DF;

const GL_NEAREST:                u32 = 0x2600;
const GL_LINEAR:                 u32 = 0x2601;
const GL_NEAREST_MIPMAP_NEAREST: u32 = 0x2700;
const GL_LINEAR_MIPMAP_NEAREST:  u32 = 0x2701;
const GL_NEAREST_MIPMAP_LINEAR:  u32 = 0x2702;
const GL_LINEAR_MIPMAP_LINEAR:   u32 = 0x2703;

const GL_TEXTURE_MAG_FILTER:       u32 = 0x2800;
const GL_TEXTURE_MIN_FILTER:       u32 = 0x2801;
const GL_TEXTURE_WRAP_S:           u32 = 0x2802;
const GL_TEXTURE_WRAP_T:           u32 = 0x2803;
const GL_TEXTURE_WRAP_R:           u32 = 0x8072;
const GL_TEXTURE_MIN_LOD:          u32 = 0x813A;
const GL_TEXTURE_MAX_LOD:          u32 = 0x813B;
const GL_TEXTURE_BASE_LEVEL:       u32 = 0x813C;
const GL_TEXTURE_MAX_LEVEL:        u32 = 0x813D;
const GL_TEXTURE_COMPARE_MODE:     u32 = 0x884C;
const GL_TEXTURE_COMPARE_FUNC:     u32 = 0x884D;
const GL_COMPARE_REF_TO_TEXTURE:   u32 = 0x884E;
const GL_TEXTURE_IMMUTABLE_LEVELS: u32 = 0x82DF;
const GL_TEXTURE_IMMUTABLE_FORMAT: u32 = 0x912F;

const GL_REPEAT:          u32 = 0x2901;
const GL_CLAMP_TO_EDGE:   u32 = 0x812F;
const GL_MIRRORED_REPEAT: u32 = 0x8370;

// ---- Shaders, Programs, Precision & Uniform Types --------------------------

const GL_FRAGMENT_SHADER: u32 = 0x8B30;
const GL_VERTEX_SHADER:   u32 = 0x8B31;

const GL_LOW_FLOAT:    u32 = 0x8DF0;
const GL_MEDIUM_FLOAT: u32 = 0x8DF1;
const GL_HIGH_FLOAT:   u32 = 0x8DF2;
const GL_LOW_INT:      u32 = 0x8DF3;
const GL_MEDIUM_INT:   u32 = 0x8DF4;
const GL_HIGH_INT:     u32 = 0x8DF5;

const GL_SHADER_TYPE:                          u32 = 0x8B4F;
const GL_DELETE_STATUS:                        u32 = 0x8B80;
const GL_COMPILE_STATUS:                       u32 = 0x8B81;
const GL_LINK_STATUS:                          u32 = 0x8B82;
const GL_VALIDATE_STATUS:                      u32 = 0x8B83;
const GL_INFO_LOG_LENGTH:                      u32 = 0x8B84;
const GL_ATTACHED_SHADERS:                     u32 = 0x8B85;
const GL_ACTIVE_UNIFORMS:                      u32 = 0x8B86;
const GL_ACTIVE_UNIFORM_MAX_LENGTH:            u32 = 0x8B87;
const GL_SHADER_SOURCE_LENGTH:                 u32 = 0x8B88;
const GL_ACTIVE_ATTRIBUTES:                    u32 = 0x8B89;
const GL_ACTIVE_ATTRIBUTE_MAX_LENGTH:          u32 = 0x8B8A;
const GL_ACTIVE_UNIFORM_BLOCK_MAX_NAME_LENGTH: u32 = 0x8A35;
const GL_ACTIVE_UNIFORM_BLOCKS:                u32 = 0x8A36;
const GL_SHADER_COMPILER:                      u32 = 0x8DFA;

const GL_FLOAT_VEC2:                    u32 = 0x8B50;
const GL_FLOAT_VEC3:                    u32 = 0x8B51;
const GL_FLOAT_VEC4:                    u32 = 0x8B52;
const GL_INT_VEC2:                      u32 = 0x8B53;
const GL_INT_VEC3:                      u32 = 0x8B54;
const GL_INT_VEC4:                      u32 = 0x8B55;
const GL_BOOL:                          u32 = 0x8B56;
const GL_BOOL_VEC2:                     u32 = 0x8B57;
const GL_BOOL_VEC3:                     u32 = 0x8B58;
const GL_BOOL_VEC4:                     u32 = 0x8B59;
const GL_FLOAT_MAT2:                    u32 = 0x8B5A;
const GL_FLOAT_MAT3:                    u32 = 0x8B5B;
const GL_FLOAT_MAT4:                    u32 = 0x8B5C;
const GL_SAMPLER_2D:                    u32 = 0x8B5E;
const GL_SAMPLER_3D:                    u32 = 0x8B5F;
const GL_SAMPLER_CUBE:                  u32 = 0x8B60;
const GL_SAMPLER_2D_SHADOW:             u32 = 0x8B62;
const GL_FLOAT_MAT2X3:                  u32 = 0x8B65;
const GL_FLOAT_MAT2X4:                  u32 = 0x8B66;
const GL_FLOAT_MAT3X2:                  u32 = 0x8B67;
const GL_FLOAT_MAT3X4:                  u32 = 0x8B68;
const GL_FLOAT_MAT4X2:                  u32 = 0x8B69;
const GL_FLOAT_MAT4X3:                  u32 = 0x8B6A;
const GL_SAMPLER_2D_ARRAY:              u32 = 0x8DC1;
const GL_SAMPLER_2D_ARRAY_SHADOW:       u32 = 0x8DC4;
const GL_SAMPLER_CUBE_SHADOW:           u32 = 0x8DC5;
const GL_UNSIGNED_INT_VEC2:             u32 = 0x8DC6;
const GL_UNSIGNED_INT_VEC3:             u32 = 0x8DC7;
const GL_UNSIGNED_INT_VEC4:             u32 = 0x8DC8;
const GL_INT_SAMPLER_2D:                u32 = 0x8DCA;
const GL_INT_SAMPLER_3D:                u32 = 0x8DCB;
const GL_INT_SAMPLER_CUBE:              u32 = 0x8DCC;
const GL_INT_SAMPLER_2D_ARRAY:          u32 = 0x8DCF;
const GL_UNSIGNED_INT_SAMPLER_2D:       u32 = 0x8DD2;
const GL_UNSIGNED_INT_SAMPLER_3D:       u32 = 0x8DD3;
const GL_UNSIGNED_INT_SAMPLER_CUBE:     u32 = 0x8DD4;
const GL_UNSIGNED_INT_SAMPLER_2D_ARRAY: u32 = 0x8DD7;

// ---- Uniform Block & Uniform Queries (WebGL 2.0) ---------------------------

const GL_UNIFORM_TYPE:                                u32 = 0x8A37;
const GL_UNIFORM_SIZE:                                u32 = 0x8A38;
const GL_UNIFORM_BLOCK_INDEX:                         u32 = 0x8A3A;
const GL_UNIFORM_OFFSET:                              u32 = 0x8A3B;
const GL_UNIFORM_ARRAY_STRIDE:                        u32 = 0x8A3C;
const GL_UNIFORM_MATRIX_STRIDE:                       u32 = 0x8A3D;
const GL_UNIFORM_IS_ROW_MAJOR:                        u32 = 0x8A3E;
const GL_UNIFORM_BLOCK_BINDING:                       u32 = 0x8A3F;
const GL_UNIFORM_BLOCK_DATA_SIZE:                     u32 = 0x8A40;
const GL_UNIFORM_BLOCK_ACTIVE_UNIFORMS:               u32 = 0x8A42;
const GL_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES:        u32 = 0x8A43;
const GL_UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER:   u32 = 0x8A44;
const GL_UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER: u32 = 0x8A46;

// ---- Vertex Attribute Queries ----------------------------------------------

const GL_VERTEX_ATTRIB_ARRAY_ENABLED:        u32 = 0x8622;
const GL_VERTEX_ATTRIB_ARRAY_SIZE:           u32 = 0x8623;
const GL_VERTEX_ATTRIB_ARRAY_STRIDE:         u32 = 0x8624;
const GL_VERTEX_ATTRIB_ARRAY_TYPE:           u32 = 0x8625;
const GL_CURRENT_VERTEX_ATTRIB:              u32 = 0x8626;
const GL_VERTEX_ATTRIB_ARRAY_NORMALIZED:     u32 = 0x886A;
const GL_VERTEX_ATTRIB_ARRAY_POINTER:        u32 = 0x8645;
const GL_VERTEX_ATTRIB_ARRAY_BUFFER_BINDING: u32 = 0x889F;
const GL_VERTEX_ATTRIB_ARRAY_INTEGER:        u32 = 0x88FD;
const GL_VERTEX_ATTRIB_ARRAY_DIVISOR:        u32 = 0x88FE;

// ---- Framebuffers, Renderbuffers, Read & Draw Buffers ----------------------

const GL_COLOR:   u32 = 0x1800;
const GL_DEPTH:   u32 = 0x1801;
const GL_STENCIL: u32 = 0x1802;

const GL_READ_BUFFER: u32 = 0x0C02;

const GL_DRAW_BUFFER0:  u32 = 0x8825;
const GL_DRAW_BUFFER1:  u32 = 0x8826;
const GL_DRAW_BUFFER2:  u32 = 0x8827;
const GL_DRAW_BUFFER3:  u32 = 0x8828;
const GL_DRAW_BUFFER4:  u32 = 0x8829;
const GL_DRAW_BUFFER5:  u32 = 0x882A;
const GL_DRAW_BUFFER6:  u32 = 0x882B;
const GL_DRAW_BUFFER7:  u32 = 0x882C;
const GL_DRAW_BUFFER8:  u32 = 0x882D;
const GL_DRAW_BUFFER9:  u32 = 0x882E;
const GL_DRAW_BUFFER10: u32 = 0x882F;
const GL_DRAW_BUFFER11: u32 = 0x8830;
const GL_DRAW_BUFFER12: u32 = 0x8831;
const GL_DRAW_BUFFER13: u32 = 0x8832;
const GL_DRAW_BUFFER14: u32 = 0x8833;
const GL_DRAW_BUFFER15: u32 = 0x8834;

const GL_FRAMEBUFFER:      u32 = 0x8D40;
const GL_RENDERBUFFER:     u32 = 0x8D41;
const GL_READ_FRAMEBUFFER: u32 = 0x8CA8;
const GL_DRAW_FRAMEBUFFER: u32 = 0x8CA9;

const GL_COLOR_ATTACHMENT0:        u32 = 0x8CE0;
const GL_COLOR_ATTACHMENT1:        u32 = 0x8CE1;
const GL_COLOR_ATTACHMENT2:        u32 = 0x8CE2;
const GL_COLOR_ATTACHMENT3:        u32 = 0x8CE3;
const GL_COLOR_ATTACHMENT4:        u32 = 0x8CE4;
const GL_COLOR_ATTACHMENT5:        u32 = 0x8CE5;
const GL_COLOR_ATTACHMENT6:        u32 = 0x8CE6;
const GL_COLOR_ATTACHMENT7:        u32 = 0x8CE7;
const GL_COLOR_ATTACHMENT8:        u32 = 0x8CE8;
const GL_COLOR_ATTACHMENT9:        u32 = 0x8CE9;
const GL_COLOR_ATTACHMENT10:       u32 = 0x8CEA;
const GL_COLOR_ATTACHMENT11:       u32 = 0x8CEB;
const GL_COLOR_ATTACHMENT12:       u32 = 0x8CEC;
const GL_COLOR_ATTACHMENT13:       u32 = 0x8CED;
const GL_COLOR_ATTACHMENT14:       u32 = 0x8CEE;
const GL_COLOR_ATTACHMENT15:       u32 = 0x8CEF;
const GL_DEPTH_ATTACHMENT:         u32 = 0x8D00;
const GL_STENCIL_ATTACHMENT:       u32 = 0x8D20;
const GL_DEPTH_STENCIL_ATTACHMENT: u32 = 0x821A;

const GL_FRAMEBUFFER_COMPLETE:                      u32 = 0x8CD5;
const GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT:         u32 = 0x8CD6;
const GL_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT: u32 = 0x8CD7;
const GL_FRAMEBUFFER_INCOMPLETE_DIMENSIONS:         u32 = 0x8CD9;
const GL_FRAMEBUFFER_UNSUPPORTED:                   u32 = 0x8CDD;
const GL_FRAMEBUFFER_INCOMPLETE_MULTISAMPLE:        u32 = 0x8D56;

const GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE:           u32 = 0x8CD0;
const GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME:           u32 = 0x8CD1;
const GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL:         u32 = 0x8CD2;
const GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE: u32 = 0x8CD3;
const GL_FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER:         u32 = 0x8CD4;
const GL_FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING:        u32 = 0x8210;
const GL_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE:        u32 = 0x8211;
const GL_FRAMEBUFFER_ATTACHMENT_RED_SIZE:              u32 = 0x8212;
const GL_FRAMEBUFFER_ATTACHMENT_GREEN_SIZE:            u32 = 0x8213;
const GL_FRAMEBUFFER_ATTACHMENT_BLUE_SIZE:             u32 = 0x8214;
const GL_FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE:            u32 = 0x8215;
const GL_FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE:            u32 = 0x8216;
const GL_FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE:          u32 = 0x8217;
const GL_FRAMEBUFFER_DEFAULT:                          u32 = 0x8218;
const GL_UNSIGNED_NORMALIZED:                          u32 = 0x8C17;
const GL_SIGNED_NORMALIZED:                            u32 = 0x8F9C;

const GL_RENDERBUFFER_WIDTH:           u32 = 0x8D42;
const GL_RENDERBUFFER_HEIGHT:          u32 = 0x8D43;
const GL_RENDERBUFFER_INTERNAL_FORMAT: u32 = 0x8D44;
const GL_RENDERBUFFER_RED_SIZE:        u32 = 0x8D50;
const GL_RENDERBUFFER_GREEN_SIZE:      u32 = 0x8D51;
const GL_RENDERBUFFER_BLUE_SIZE:       u32 = 0x8D52;
const GL_RENDERBUFFER_ALPHA_SIZE:      u32 = 0x8D53;
const GL_RENDERBUFFER_DEPTH_SIZE:      u32 = 0x8D54;
const GL_RENDERBUFFER_STENCIL_SIZE:    u32 = 0x8D55;
const GL_RENDERBUFFER_SAMPLES:         u32 = 0x8CAB;
const GL_NUM_SAMPLE_COUNTS:            u32 = 0x9380;

// ---- Hints, State Getters & Implementation Limits --------------------------

const GL_DONT_CARE:                       u32 = 0x1100;
const GL_FASTEST:                         u32 = 0x1101;
const GL_NICEST:                          u32 = 0x1102;
const GL_GENERATE_MIPMAP_HINT:            u32 = 0x8192;
const GL_FRAGMENT_SHADER_DERIVATIVE_HINT: u32 = 0x8B8B;

const GL_VENDOR:                   u32 = 0x1F00;
const GL_RENDERER:                 u32 = 0x1F01;
const GL_VERSION:                  u32 = 0x1F02;
const GL_SHADING_LANGUAGE_VERSION: u32 = 0x8B8C;

const GL_LINE_WIDTH:                       u32 = 0x0B21;
const GL_ALIASED_POINT_SIZE_RANGE:         u32 = 0x846D;
const GL_ALIASED_LINE_WIDTH_RANGE:         u32 = 0x846E;
const GL_CULL_FACE_MODE:                   u32 = 0x0B45;
const GL_FRONT_FACE:                       u32 = 0x0B46;
const GL_DEPTH_RANGE:                      u32 = 0x0B70;
const GL_DEPTH_WRITEMASK:                  u32 = 0x0B72;
const GL_DEPTH_CLEAR_VALUE:                u32 = 0x0B73;
const GL_DEPTH_FUNC:                       u32 = 0x0B74;
const GL_STENCIL_CLEAR_VALUE:              u32 = 0x0B91;
const GL_STENCIL_FUNC:                     u32 = 0x0B92;
const GL_STENCIL_VALUE_MASK:               u32 = 0x0B93;
const GL_STENCIL_FAIL:                     u32 = 0x0B94;
const GL_STENCIL_PASS_DEPTH_FAIL:          u32 = 0x0B95;
const GL_STENCIL_PASS_DEPTH_PASS:          u32 = 0x0B96;
const GL_STENCIL_REF:                      u32 = 0x0B97;
const GL_STENCIL_WRITEMASK:                u32 = 0x0B98;
const GL_STENCIL_BACK_FUNC:                u32 = 0x8800;
const GL_STENCIL_BACK_FAIL:                u32 = 0x8801;
const GL_STENCIL_BACK_PASS_DEPTH_FAIL:     u32 = 0x8802;
const GL_STENCIL_BACK_PASS_DEPTH_PASS:     u32 = 0x8803;
const GL_STENCIL_BACK_REF:                 u32 = 0x8CA3;
const GL_STENCIL_BACK_VALUE_MASK:          u32 = 0x8CA4;
const GL_STENCIL_BACK_WRITEMASK:           u32 = 0x8CA5;
const GL_VIEWPORT:                         u32 = 0x0BA2;
const GL_SCISSOR_BOX:                      u32 = 0x0C10;
const GL_COLOR_CLEAR_VALUE:                u32 = 0x0C22;
const GL_COLOR_WRITEMASK:                  u32 = 0x0C23;
const GL_SUBPIXEL_BITS:                    u32 = 0x0D50;
const GL_RED_BITS:                         u32 = 0x0D52;
const GL_GREEN_BITS:                       u32 = 0x0D53;
const GL_BLUE_BITS:                        u32 = 0x0D54;
const GL_ALPHA_BITS:                       u32 = 0x0D55;
const GL_DEPTH_BITS:                       u32 = 0x0D56;
const GL_STENCIL_BITS:                     u32 = 0x0D57;
const GL_POLYGON_OFFSET_UNITS:             u32 = 0x2A00;
const GL_POLYGON_OFFSET_FACTOR:            u32 = 0x8038;
const GL_SAMPLE_BUFFERS:                   u32 = 0x80A8;
const GL_SAMPLES:                          u32 = 0x80A9;
const GL_SAMPLE_COVERAGE_VALUE:            u32 = 0x80AA;
const GL_SAMPLE_COVERAGE_INVERT:           u32 = 0x80AB;
const GL_NUM_COMPRESSED_TEXTURE_FORMATS:   u32 = 0x86A2;
const GL_COMPRESSED_TEXTURE_FORMATS:       u32 = 0x86A3;
const GL_IMPLEMENTATION_COLOR_READ_TYPE:   u32 = 0x8B9A;
const GL_IMPLEMENTATION_COLOR_READ_FORMAT: u32 = 0x8B9B;
const GL_ACTIVE_TEXTURE:                   u32 = 0x84E0;
const GL_CURRENT_PROGRAM:                  u32 = 0x8B8D;
const GL_ARRAY_BUFFER_BINDING:             u32 = 0x8894;
const GL_ELEMENT_ARRAY_BUFFER_BINDING:     u32 = 0x8895;
const GL_VERTEX_ARRAY_BINDING:             u32 = 0x85B5;
const GL_FRAMEBUFFER_BINDING:              u32 = 0x8CA6;
const GL_DRAW_FRAMEBUFFER_BINDING:         u32 = 0x8CA6;
const GL_READ_FRAMEBUFFER_BINDING:         u32 = 0x8CAA;
const GL_RENDERBUFFER_BINDING:             u32 = 0x8CA7;
const GL_TEXTURE_BINDING_2D:               u32 = 0x8069;
const GL_TEXTURE_BINDING_3D:               u32 = 0x806A;
const GL_TEXTURE_BINDING_CUBE_MAP:         u32 = 0x8514;
const GL_TEXTURE_BINDING_2D_ARRAY:         u32 = 0x8C1D;
const GL_UNIFORM_BUFFER_OFFSET_ALIGNMENT:  u32 = 0x8A34;
const GL_SAMPLER_BINDING:                  u32 = 0x8919;

const GL_MAX_TEXTURE_SIZE:                         u32 = 0x0D33;
const GL_MAX_VIEWPORT_DIMS:                        u32 = 0x0D3A;
const GL_MAX_3D_TEXTURE_SIZE:                      u32 = 0x8073;
const GL_MAX_ELEMENTS_VERTICES:                    u32 = 0x80E8;
const GL_MAX_ELEMENTS_INDICES:                     u32 = 0x80E9;
const GL_MAX_RENDERBUFFER_SIZE:                    u32 = 0x84E8;
const GL_MAX_TEXTURE_LOD_BIAS:                     u32 = 0x84FD;
const GL_MAX_CUBE_MAP_TEXTURE_SIZE:                u32 = 0x851C;
const GL_MAX_DRAW_BUFFERS:                         u32 = 0x8824;
const GL_MAX_VERTEX_ATTRIBS:                       u32 = 0x8869;
const GL_MAX_TEXTURE_IMAGE_UNITS:                  u32 = 0x8872;
const GL_MAX_ARRAY_TEXTURE_LAYERS:                 u32 = 0x88FF;
const GL_MIN_PROGRAM_TEXEL_OFFSET:                 u32 = 0x8904;
const GL_MAX_PROGRAM_TEXEL_OFFSET:                 u32 = 0x8905;
const GL_MAX_VERTEX_UNIFORM_BLOCKS:                u32 = 0x8A2B;
const GL_MAX_FRAGMENT_UNIFORM_BLOCKS:              u32 = 0x8A2D;
const GL_MAX_COMBINED_UNIFORM_BLOCKS:              u32 = 0x8A2E;
const GL_MAX_UNIFORM_BUFFER_BINDINGS:              u32 = 0x8A2F;
const GL_MAX_UNIFORM_BLOCK_SIZE:                   u32 = 0x8A30;
const GL_MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS:   u32 = 0x8A31;
const GL_MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS: u32 = 0x8A33;
const GL_MAX_FRAGMENT_UNIFORM_COMPONENTS:          u32 = 0x8B49;
const GL_MAX_VERTEX_UNIFORM_COMPONENTS:            u32 = 0x8B4A;
const GL_MAX_VARYING_COMPONENTS:                   u32 = 0x8B4B;
const GL_MAX_VERTEX_TEXTURE_IMAGE_UNITS:           u32 = 0x8B4C;
const GL_MAX_COMBINED_TEXTURE_IMAGE_UNITS:         u32 = 0x8B4D;
const GL_MAX_COLOR_ATTACHMENTS:                    u32 = 0x8CDF;
const GL_MAX_SAMPLES:                              u32 = 0x8D57;
const GL_MAX_ELEMENT_INDEX:                        u32 = 0x8D6B;
const GL_MAX_VERTEX_UNIFORM_VECTORS:               u32 = 0x8DFB;
const GL_MAX_VARYING_VECTORS:                      u32 = 0x8DFC;
const GL_MAX_FRAGMENT_UNIFORM_VECTORS:             u32 = 0x8DFD;
const GL_MAX_SERVER_WAIT_TIMEOUT:                  u32 = 0x9111;
const GL_MAX_VERTEX_OUTPUT_COMPONENTS:             u32 = 0x9122;
const GL_MAX_FRAGMENT_INPUT_COMPONENTS:            u32 = 0x9125;
const GL_MAX_CLIENT_WAIT_TIMEOUT_WEBGL:            u32 = 0x9247;

// ---- Sync, Occlusion Queries & Transform Feedback (WebGL 2.0) --------------

const GL_OBJECT_TYPE:                u32 = 0x9112;
const GL_SYNC_CONDITION:             u32 = 0x9113;
const GL_SYNC_STATUS:                u32 = 0x9114;
const GL_SYNC_FLAGS:                 u32 = 0x9115;
const GL_SYNC_FENCE:                 u32 = 0x9116;
const GL_SYNC_GPU_COMMANDS_COMPLETE: u32 = 0x9117;
const GL_UNSIGNALED:                 u32 = 0x9118;
const GL_SIGNALED:                   u32 = 0x9119;
const GL_ALREADY_SIGNALED:           u32 = 0x911A;
const GL_TIMEOUT_EXPIRED:            u32 = 0x911B;
const GL_CONDITION_SATISFIED:        u32 = 0x911C;
const GL_WAIT_FAILED:                u32 = 0x911D;
const GL_SYNC_FLUSH_COMMANDS_BIT:    u32 = 0x00000001;

const GL_CURRENT_QUERY:                   u32 = 0x8865;
const GL_QUERY_RESULT:                    u32 = 0x8866;
const GL_QUERY_RESULT_AVAILABLE:          u32 = 0x8867;
const GL_ANY_SAMPLES_PASSED:              u32 = 0x8C2F;
const GL_ANY_SAMPLES_PASSED_CONSERVATIVE: u32 = 0x8D6A;

const GL_TRANSFORM_FEEDBACK_VARYING_MAX_LENGTH:         u32 = 0x8C76;
const GL_TRANSFORM_FEEDBACK_BUFFER_MODE:                u32 = 0x8C7F;
const GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS:    u32 = 0x8C80;
const GL_TRANSFORM_FEEDBACK_VARYINGS:                   u32 = 0x8C83;
const GL_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN:         u32 = 0x8C88;
const GL_MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS: u32 = 0x8C8A;
const GL_MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS:       u32 = 0x8C8B;
const GL_INTERLEAVED_ATTRIBS:                           u32 = 0x8C8C;
const GL_SEPARATE_ATTRIBS:                              u32 = 0x8C8D;
const GL_TRANSFORM_FEEDBACK:                            u32 = 0x8E22;
const GL_TRANSFORM_FEEDBACK_PAUSED:                     u32 = 0x8E23;
const GL_TRANSFORM_FEEDBACK_ACTIVE:                     u32 = 0x8E24;
const GL_TRANSFORM_FEEDBACK_BINDING:                    u32 = 0x8E25;

// ---- Common WebGL Extension Constants --------------------------------------

const GL_TEXTURE_MAX_ANISOTROPY_EXT:          u32 = 0x84FE;
const GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT:      u32 = 0x84FF;
const GL_HALF_FLOAT_OES:                      u32 = 0x8D61;
const GL_UNSIGNED_INT_24_8_WEBGL:             u32 = 0x84FA;
const GL_UNMASKED_VENDOR_WEBGL:               u32 = 0x9245;
const GL_UNMASKED_RENDERER_WEBGL:             u32 = 0x9246;
const GL_COMPLETION_STATUS_KHR:               u32 = 0x91B1;
const GL_QUERY_COUNTER_BITS_EXT:              u32 = 0x8864;
const GL_TIME_ELAPSED_EXT:                    u32 = 0x88BF;
const GL_TIMESTAMP_EXT:                       u32 = 0x8E28;
const GL_GPU_DISJOINT_EXT:                    u32 = 0x8FBB;
const GL_FRAGMENT_SHADER_DERIVATIVE_HINT_OES: u32 = 0x8B8B;
const GL_VERTEX_ARRAY_BINDING_OES:            u32 = 0x85B5;
const GL_VERTEX_ATTRIB_ARRAY_DIVISOR_ANGLE:   u32 = 0x88FE;
const GL_RGBA16F_EXT:                         u32 = 0x881A;
const GL_RGB16F_EXT:                          u32 = 0x881B;
const GL_RGBA32F_EXT:                         u32 = 0x8814;
const GL_RGB32F_EXT:                          u32 = 0x8815;

// WebGL 2.0 MAX_CLIENT_WAIT_TIMEOUT_WEBGL ceiling (1000ms in nanoseconds).
const WEBGL2_MAX_CLIENT_WAIT_TIMEOUT_NS: u64 = 1000000000;
