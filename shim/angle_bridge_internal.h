// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/angle_bridge_internal.h - Shared ABI types, dynamic EGL/GLES 2.0+3.0
// dispatch tables, BridgeCtx state, software fallback tables, and internal
// helper prototypes shared across all C11 bridge translation units.

#ifndef GOOSE_WEBGL_ANGLE_BRIDGE_INTERNAL_H
#define GOOSE_WEBGL_ANGLE_BRIDGE_INTERNAL_H

#ifndef _WIN32
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#endif

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#define WEBGL_APIENTRY __stdcall
typedef HMODULE WebGlLibHandle;
#else
#include <dlfcn.h>
#include <unistd.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif
#define WEBGL_APIENTRY
typedef void *WebGlLibHandle;
#endif

// ============================================================================
// Goose <-> C ABI slice structs
// ============================================================================

typedef struct {
    const uint8_t *data;
    int64_t        len;
} WebGlBytesRo;

typedef struct {
    uint8_t *data;
    int64_t  len;
} WebGlBytesRw;

typedef struct {
    const float *data;
    int64_t      len;
} WebGlFloatsRo;

typedef struct {
    float  *data;
    int64_t len;
} WebGlFloatsRw;

typedef struct {
    const int32_t *data;
    int64_t        len;
} WebGlIntsRo;

typedef struct {
    int32_t *data;
    int64_t  len;
} WebGlIntsRw;

typedef struct {
    const uint32_t *data;
    int64_t         len;
} WebGlUintsRo;

typedef struct {
    uint32_t *data;
    int64_t   len;
} WebGlUintsRw;

typedef struct {
    int64_t *data;
    int64_t  len;
} WebGlI64sRw;

// ============================================================================
// Pinned EGL 1.4/1.5 & GLES 2.0/3.0 types and constants (zero SDK headers)
// ============================================================================

typedef void         *WebGlEglDisplay;
typedef void         *WebGlEglConfig;
typedef void         *WebGlEglSurface;
typedef void         *WebGlEglContext;
typedef unsigned int  WebGlEglBool;
typedef int32_t       WebGlEglInt;
typedef unsigned int  WebGlEglEnum;
typedef void         *WebGlEglNativeDisplay;

typedef uint32_t      WebGlEnum;
typedef uint32_t      WebGlBitfield;
typedef uint32_t      WebGlUint;
typedef int32_t       WebGlInt;
typedef int32_t       WebGlSizei;
typedef ptrdiff_t     WebGlSizeiptr;
typedef ptrdiff_t     WebGlIntptr;
typedef uint8_t       WebGlBoolean;
typedef float         WebGlFloat;
typedef int64_t       WebGlInt64;
typedef uint64_t      WebGlUint64;
typedef void         *WebGlSync;

#define WEBGL_EGL_FALSE                  0u
#define WEBGL_EGL_TRUE                   1u
#define WEBGL_EGL_NO_DISPLAY             ((WebGlEglDisplay)0)
#define WEBGL_EGL_NO_SURFACE             ((WebGlEglSurface)0)
#define WEBGL_EGL_NO_CONTEXT             ((WebGlEglContext)0)
#define WEBGL_EGL_DEFAULT_DISPLAY        ((WebGlEglNativeDisplay)0)

#define WEBGL_EGL_NONE                   0x3038
#define WEBGL_EGL_RED_SIZE               0x3024
#define WEBGL_EGL_GREEN_SIZE             0x3023
#define WEBGL_EGL_BLUE_SIZE              0x3022
#define WEBGL_EGL_ALPHA_SIZE             0x3021
#define WEBGL_EGL_DEPTH_SIZE             0x3025
#define WEBGL_EGL_STENCIL_SIZE           0x3026
#define WEBGL_EGL_SURFACE_TYPE           0x3033
#define WEBGL_EGL_RENDERABLE_TYPE        0x3040
#define WEBGL_EGL_PBUFFER_BIT            0x0001
#define WEBGL_EGL_OPENGL_ES2_BIT         0x0004
#define WEBGL_EGL_OPENGL_ES3_BIT         0x0040
#define WEBGL_EGL_WIDTH                                        0x3057
#define WEBGL_EGL_HEIGHT                                       0x3056
#define WEBGL_EGL_EXTENSIONS                                   0x3055
#define WEBGL_EGL_OPENGL_ES_API                                0x30A0u
#define WEBGL_EGL_CONTEXT_CLIENT_VERSION                       0x3098
#define WEBGL_EGL_CONTEXT_OPENGL_ROBUST_ACCESS_EXT             0x30BF
#define WEBGL_EGL_PLATFORM_ANGLE_ANGLE                         0x3202
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE                    0x3203
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_DEFAULT_ANGLE            0x3206
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_D3D11_ANGLE              0x3208
#define WEBGL_EGL_PLATFORM_ANGLE_DEVICE_TYPE_ANGLE             0x3209
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_OPENGL_ANGLE             0x320D
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_OPENGLES_ANGLE           0x320E
#define WEBGL_EGL_CONTEXT_WEBGL_COMPATIBILITY_ANGLE            0x33AC
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_VULKAN_ANGLE             0x3450
#define WEBGL_EGL_ROBUST_RESOURCE_INITIALIZATION_ANGLE         0x3453
#define WEBGL_EGL_PLATFORM_ANGLE_DEVICE_TYPE_SWIFTSHADER_ANGLE 0x3487
#define WEBGL_EGL_PLATFORM_ANGLE_TYPE_METAL_ANGLE              0x3489

#define WEBGL_GL_NONE                                0x0000u
#define WEBGL_GL_NO_ERROR                            0x0000u
#define WEBGL_GL_MAP_READ_BIT                        0x0001u
#define WEBGL_GL_COLOR_BUFFER_BIT                    0x4000u
#define WEBGL_GL_DEPTH_BUFFER_BIT                    0x0100u
#define WEBGL_GL_STENCIL_BUFFER_BIT                  0x0400u
#define WEBGL_GL_SCISSOR_TEST                        0x0C11u
#define WEBGL_GL_UNPACK_ROW_LENGTH                   0x0CF2u
#define WEBGL_GL_UNPACK_SKIP_ROWS                    0x0CF3u
#define WEBGL_GL_UNPACK_SKIP_PIXELS                  0x0CF4u
#define WEBGL_GL_UNPACK_ALIGNMENT                    0x0CF5u
#define WEBGL_GL_PACK_ROW_LENGTH                     0x0D02u
#define WEBGL_GL_PACK_SKIP_ROWS                      0x0D03u
#define WEBGL_GL_PACK_SKIP_PIXELS                    0x0D04u
#define WEBGL_GL_PACK_ALIGNMENT                      0x0D05u
#define WEBGL_GL_UNPACK_SKIP_IMAGES                  0x806Du
#define WEBGL_GL_UNPACK_IMAGE_HEIGHT                 0x806Eu
#define WEBGL_GL_TEXTURE_2D                          0x0DE1u
#define WEBGL_GL_TEXTURE_3D                          0x806Fu
#define WEBGL_GL_TEXTURE_CUBE_MAP                    0x8513u
#define WEBGL_GL_TEXTURE_CUBE_MAP_POSITIVE_X         0x8515u
#define WEBGL_GL_TEXTURE_CUBE_MAP_NEGATIVE_Z         0x851Au
#define WEBGL_GL_TEXTURE_2D_ARRAY                    0x8C1Au
#define WEBGL_GL_TEXTURE_BINDING_2D                  0x8069u
#define WEBGL_GL_TEXTURE0                            0x84C0u
#define WEBGL_GL_BYTE                                0x1400u
#define WEBGL_GL_UNSIGNED_BYTE                       0x1401u
#define WEBGL_GL_SHORT                               0x1402u
#define WEBGL_GL_UNSIGNED_SHORT                      0x1403u
#define WEBGL_GL_INT                                 0x1404u
#define WEBGL_GL_UNSIGNED_INT                        0x1405u
#define WEBGL_GL_FLOAT                               0x1406u
#define WEBGL_GL_HALF_FLOAT                          0x140Bu
#define WEBGL_GL_HALF_FLOAT_OES                      0x8D61u
#define WEBGL_GL_UNSIGNED_SHORT_4_4_4_4              0x8033u
#define WEBGL_GL_UNSIGNED_SHORT_5_5_5_1              0x8034u
#define WEBGL_GL_UNSIGNED_SHORT_5_6_5                0x8363u
#define WEBGL_GL_UNSIGNED_INT_2_10_10_10_REV         0x8368u
#define WEBGL_GL_UNSIGNED_INT_24_8                   0x84FAu
#define WEBGL_GL_UNSIGNED_INT_10F_11F_11F_REV        0x8C3Bu
#define WEBGL_GL_UNSIGNED_INT_5_9_9_9_REV            0x8C3Eu
#define WEBGL_GL_FLOAT_32_UNSIGNED_INT_24_8_REV      0x8DADu
#define WEBGL_GL_DEPTH_COMPONENT                     0x1902u
#define WEBGL_GL_RED                                 0x1903u
#define WEBGL_GL_ALPHA                               0x1906u
#define WEBGL_GL_RGB                                 0x1907u
#define WEBGL_GL_RGBA                                0x1908u
#define WEBGL_GL_LUMINANCE                           0x1909u
#define WEBGL_GL_LUMINANCE_ALPHA                     0x190Au
#define WEBGL_GL_RG                                  0x8227u
#define WEBGL_GL_RG_INTEGER                          0x8228u
#define WEBGL_GL_DEPTH_STENCIL                       0x84F9u
#define WEBGL_GL_RED_INTEGER                         0x8D94u
#define WEBGL_GL_RGB_INTEGER                         0x8D98u
#define WEBGL_GL_RGBA_INTEGER                        0x8D99u
#define WEBGL_GL_VENDOR                              0x1F00u
#define WEBGL_GL_RENDERER                            0x1F01u
#define WEBGL_GL_VERSION                             0x1F02u
#define WEBGL_GL_EXTENSIONS                          0x1F03u
#define WEBGL_GL_NUM_EXTENSIONS                      0x821Du
#define WEBGL_GL_NEAREST                             0x2600
#define WEBGL_GL_LINEAR                              0x2601
#define WEBGL_GL_NEAREST_MIPMAP_LINEAR               0x2702
#define WEBGL_GL_TEXTURE_MAG_FILTER                  0x2800u
#define WEBGL_GL_TEXTURE_MIN_FILTER                  0x2801u
#define WEBGL_GL_TEXTURE_WRAP_S                      0x2802u
#define WEBGL_GL_TEXTURE_WRAP_T                      0x2803u
#define WEBGL_GL_TEXTURE_WRAP_R                      0x8072u
#define WEBGL_GL_TEXTURE_MIN_LOD                     0x813Au
#define WEBGL_GL_TEXTURE_MAX_LOD                     0x813Bu
#define WEBGL_GL_TEXTURE_BASE_LEVEL                  0x813Cu
#define WEBGL_GL_TEXTURE_MAX_LEVEL                   0x813Du
#define WEBGL_GL_TEXTURE_COMPARE_MODE                0x884Cu
#define WEBGL_GL_TEXTURE_COMPARE_FUNC                0x884Du
#define WEBGL_GL_REPEAT                              0x2901
#define WEBGL_GL_CLAMP_TO_EDGE                       0x812F
#define WEBGL_GL_LEQUAL                              0x0203
#define WEBGL_GL_ARRAY_BUFFER                        0x8892u
#define WEBGL_GL_ELEMENT_ARRAY_BUFFER                0x8893u
#define WEBGL_GL_PIXEL_PACK_BUFFER                   0x88EBu
#define WEBGL_GL_PIXEL_UNPACK_BUFFER                 0x88ECu
#define WEBGL_GL_UNIFORM_BUFFER                      0x8A11u
#define WEBGL_GL_TRANSFORM_FEEDBACK_BUFFER           0x8C8Eu
#define WEBGL_GL_COPY_READ_BUFFER                    0x8F36u
#define WEBGL_GL_COPY_WRITE_BUFFER                   0x8F37u
#define WEBGL_GL_COMPILE_STATUS                      0x8B81u
#define WEBGL_GL_LINK_STATUS                         0x8B82u
#define WEBGL_GL_VALIDATE_STATUS                     0x8B83u
#define WEBGL_GL_INFO_LOG_LENGTH                     0x8B84u
#define WEBGL_GL_FRAGMENT_SHADER                     0x8B30u
#define WEBGL_GL_VERTEX_SHADER                       0x8B31u
#define WEBGL_GL_FRAMEBUFFER                         0x8D40u
#define WEBGL_GL_RENDERBUFFER                        0x8D41u
#define WEBGL_GL_FRAMEBUFFER_BINDING                 0x8CA6u
#define WEBGL_GL_DRAW_FRAMEBUFFER_BINDING            0x8CA6u
#define WEBGL_GL_RENDERBUFFER_BINDING                0x8CA7u
#define WEBGL_GL_READ_FRAMEBUFFER                    0x8CA8u
#define WEBGL_GL_DRAW_FRAMEBUFFER                    0x8CA9u
#define WEBGL_GL_READ_FRAMEBUFFER_BINDING            0x8CAAu
#define WEBGL_GL_COLOR_ATTACHMENT0                   0x8CE0u
#define WEBGL_GL_COLOR_ATTACHMENT15                  0x8CEFu
#define WEBGL_GL_DEPTH_ATTACHMENT                    0x8D00u
#define WEBGL_GL_STENCIL_ATTACHMENT                  0x8D20u
#define WEBGL_GL_DEPTH_STENCIL_ATTACHMENT            0x821Au
#define WEBGL_GL_DEPTH_COMPONENT16                   0x81A5u
#define WEBGL_GL_DEPTH_COMPONENT24                   0x81A6u
#define WEBGL_GL_DEPTH24_STENCIL8                    0x88F0u
#define WEBGL_GL_STENCIL_INDEX8                      0x8D48u
#define WEBGL_GL_RGBA8                               0x8058u
#define WEBGL_GL_MAX_COLOR_ATTACHMENTS               0x8CDFu
#define WEBGL_GL_MAX_SAMPLES                         0x8D57u
#define WEBGL_GL_RASTERIZER_DISCARD                  0x8C89u
#define WEBGL_GL_FRONT                               0x0404u
#define WEBGL_GL_BACK                                0x0405u
#define WEBGL_GL_FRAMEBUFFER_COMPLETE                0x8CD5u
#define WEBGL_GL_FRAMEBUFFER_INCOMPLETE_MISSING      0x8CD7u
#define WEBGL_GL_SIGNALED                            0x9119u
#define WEBGL_GL_UNSIGNALED                          0x9118u
#define WEBGL_GL_ALREADY_SIGNALED                    0x911Au
#define WEBGL_GL_CONDITION_SATISFIED                 0x911Cu
#define WEBGL_GL_SYNC_GPU_COMMANDS_COMPLETE          0x9117u
#define WEBGL_GL_TEXTURE_MAX_ANISOTROPY_EXT          0x84FEu
#define WEBGL_GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT      0x84FFu
#define WEBGL_GL_COMPLETION_STATUS_KHR               0x91B1u
#define WEBGL_GL_QUERY_COUNTER_BITS_EXT              0x8864u
#define WEBGL_GL_TIME_ELAPSED_EXT                    0x88BFu
#define WEBGL_GL_TIMESTAMP_EXT                       0x8E28u
#define WEBGL_GL_GPU_DISJOINT_EXT                    0x8FBBu
#define WEBGL_GL_UNPACK_FLIP_Y_WEBGL                 0x9240u
#define WEBGL_GL_UNPACK_PREMULTIPLY_ALPHA_WEBGL      0x9241u
#define WEBGL_GL_ACTIVE_UNIFORMS                     0x8B86u
#define WEBGL_GL_ACTIVE_ATTRIBUTES                   0x8B89u

enum {
    WEBGL_REQ_AUTO_ANGLE    = 0,
    WEBGL_REQ_SOFTWARE_NULL = 1
};

enum {
    WEBGL_ACTIVE_NONE          = 0,
    WEBGL_ACTIVE_ANGLE_GLES3   = 1,
    WEBGL_ACTIVE_ANGLE_GLES2   = 2,
    WEBGL_ACTIVE_SOFTWARE_NULL = 3
};

enum {
    WEBGL_ATTR_ALPHA                   = 1u << 0,
    WEBGL_ATTR_DEPTH                   = 1u << 1,
    WEBGL_ATTR_STENCIL                 = 1u << 2,
    WEBGL_ATTR_ANTIALIAS               = 1u << 3,
    WEBGL_ATTR_PREMULTIPLIED_ALPHA     = 1u << 4,
    WEBGL_ATTR_PRESERVE_DRAWING_BUFFER = 1u << 5,
    WEBGL_ATTR_VERSION_1               = 1u << 6
};

enum {
    WEBGL_PLATFORM_AUTO        = 0,
    WEBGL_PLATFORM_D3D11       = 1,
    WEBGL_PLATFORM_VULKAN      = 2,
    WEBGL_PLATFORM_METAL       = 3,
    WEBGL_PLATFORM_OPENGL      = 4,
    WEBGL_PLATFORM_SWIFTSHADER = 5
};

// ============================================================================
// Dynamic EGL + GLES 2.0 / 3.0 function tables
// ============================================================================

typedef struct {
    WebGlEglDisplay (WEBGL_APIENTRY *eglGetDisplay)(WebGlEglNativeDisplay display_id);
    WebGlEglBool    (WEBGL_APIENTRY *eglInitialize)(WebGlEglDisplay dpy, WebGlEglInt *major, WebGlEglInt *minor);
    WebGlEglBool    (WEBGL_APIENTRY *eglTerminate)(WebGlEglDisplay dpy);
    WebGlEglBool    (WEBGL_APIENTRY *eglChooseConfig)(WebGlEglDisplay dpy, const WebGlEglInt *attribs, WebGlEglConfig *configs, WebGlEglInt config_size, WebGlEglInt *num_config);
    WebGlEglSurface (WEBGL_APIENTRY *eglCreatePbufferSurface)(WebGlEglDisplay dpy, WebGlEglConfig config, const WebGlEglInt *attribs);
    WebGlEglBool    (WEBGL_APIENTRY *eglDestroySurface)(WebGlEglDisplay dpy, WebGlEglSurface surface);
    WebGlEglBool    (WEBGL_APIENTRY *eglBindAPI)(WebGlEglEnum api);
    WebGlEglContext (WEBGL_APIENTRY *eglCreateContext)(WebGlEglDisplay dpy, WebGlEglConfig config, WebGlEglContext share, const WebGlEglInt *attribs);
    WebGlEglBool    (WEBGL_APIENTRY *eglDestroyContext)(WebGlEglDisplay dpy, WebGlEglContext ctx);
    WebGlEglBool    (WEBGL_APIENTRY *eglMakeCurrent)(WebGlEglDisplay dpy, WebGlEglSurface draw, WebGlEglSurface read, WebGlEglContext ctx);
    void           *(WEBGL_APIENTRY *eglGetProcAddress)(const char *procname);
    // Optional EGL 1.4/1.5 / ANGLE platform extension entry points
    const char     *(WEBGL_APIENTRY *eglQueryString)(WebGlEglDisplay dpy, WebGlEglInt name);
    WebGlEglDisplay (WEBGL_APIENTRY *eglGetPlatformDisplayEXT)(WebGlEglEnum platform, void *native_display, const WebGlEglInt *attrib_list);
} WebGlEglApi;

typedef struct {
    // ---- Required GLES 2.0 (WebGL 1.0) entry points ------------------------
    WebGlEnum       (WEBGL_APIENTRY *glGetError)(void);
    void            (WEBGL_APIENTRY *glFlush)(void);
    void            (WEBGL_APIENTRY *glFinish)(void);
    void            (WEBGL_APIENTRY *glHint)(WebGlEnum target, WebGlEnum mode);
    const uint8_t  *(WEBGL_APIENTRY *glGetString)(WebGlEnum name);
    void            (WEBGL_APIENTRY *glGetBooleanv)(WebGlEnum pname, WebGlBoolean *data);
    void            (WEBGL_APIENTRY *glGetIntegerv)(WebGlEnum pname, WebGlInt *data);
    void            (WEBGL_APIENTRY *glGetFloatv)(WebGlEnum pname, WebGlFloat *data);
    WebGlBoolean    (WEBGL_APIENTRY *glIsEnabled)(WebGlEnum cap);

    void            (WEBGL_APIENTRY *glViewport)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glScissor)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glDepthRangef)(WebGlFloat n, WebGlFloat f);
    void            (WEBGL_APIENTRY *glLineWidth)(WebGlFloat width);
    void            (WEBGL_APIENTRY *glPolygonOffset)(WebGlFloat factor, WebGlFloat units);
    void            (WEBGL_APIENTRY *glSampleCoverage)(WebGlFloat value, WebGlBoolean invert);
    void            (WEBGL_APIENTRY *glClearColor)(WebGlFloat r, WebGlFloat g, WebGlFloat b, WebGlFloat a);
    void            (WEBGL_APIENTRY *glClearDepthf)(WebGlFloat d);
    void            (WEBGL_APIENTRY *glClearStencil)(WebGlInt s);
    void            (WEBGL_APIENTRY *glClear)(WebGlBitfield mask);
    void            (WEBGL_APIENTRY *glColorMask)(WebGlBoolean r, WebGlBoolean g, WebGlBoolean b, WebGlBoolean a);
    void            (WEBGL_APIENTRY *glDepthMask)(WebGlBoolean flag);
    void            (WEBGL_APIENTRY *glStencilMask)(WebGlUint mask);
    void            (WEBGL_APIENTRY *glStencilMaskSeparate)(WebGlEnum face, WebGlUint mask);
    void            (WEBGL_APIENTRY *glEnable)(WebGlEnum cap);
    void            (WEBGL_APIENTRY *glDisable)(WebGlEnum cap);
    void            (WEBGL_APIENTRY *glBlendColor)(WebGlFloat r, WebGlFloat g, WebGlFloat b, WebGlFloat a);
    void            (WEBGL_APIENTRY *glBlendEquation)(WebGlEnum mode);
    void            (WEBGL_APIENTRY *glBlendEquationSeparate)(WebGlEnum modeRGB, WebGlEnum modeAlpha);
    void            (WEBGL_APIENTRY *glBlendFunc)(WebGlEnum sfactor, WebGlEnum dfactor);
    void            (WEBGL_APIENTRY *glBlendFuncSeparate)(WebGlEnum srcRGB, WebGlEnum dstRGB, WebGlEnum srcAlpha, WebGlEnum dstAlpha);
    void            (WEBGL_APIENTRY *glDepthFunc)(WebGlEnum func);
    void            (WEBGL_APIENTRY *glCullFace)(WebGlEnum mode);
    void            (WEBGL_APIENTRY *glFrontFace)(WebGlEnum mode);
    void            (WEBGL_APIENTRY *glStencilFunc)(WebGlEnum func, WebGlInt ref, WebGlUint mask);
    void            (WEBGL_APIENTRY *glStencilFuncSeparate)(WebGlEnum face, WebGlEnum func, WebGlInt ref, WebGlUint mask);
    void            (WEBGL_APIENTRY *glStencilOp)(WebGlEnum fail, WebGlEnum zfail, WebGlEnum zpass);
    void            (WEBGL_APIENTRY *glStencilOpSeparate)(WebGlEnum face, WebGlEnum sfail, WebGlEnum dpfail, WebGlEnum dppass);
    void            (WEBGL_APIENTRY *glPixelStorei)(WebGlEnum pname, WebGlInt param);

    void            (WEBGL_APIENTRY *glGenBuffers)(WebGlSizei n, WebGlUint *buffers);
    void            (WEBGL_APIENTRY *glDeleteBuffers)(WebGlSizei n, const WebGlUint *buffers);
    void            (WEBGL_APIENTRY *glBindBuffer)(WebGlEnum target, WebGlUint buffer);
    void            (WEBGL_APIENTRY *glBufferData)(WebGlEnum target, WebGlSizeiptr size, const void *data, WebGlEnum usage);
    void            (WEBGL_APIENTRY *glBufferSubData)(WebGlEnum target, WebGlIntptr offset, WebGlSizeiptr size, const void *data);
    void            (WEBGL_APIENTRY *glGetBufferParameteriv)(WebGlEnum target, WebGlEnum pname, WebGlInt *params);
    WebGlBoolean    (WEBGL_APIENTRY *glIsBuffer)(WebGlUint buffer);

    WebGlUint       (WEBGL_APIENTRY *glCreateShader)(WebGlEnum type);
    void            (WEBGL_APIENTRY *glDeleteShader)(WebGlUint shader);
    void            (WEBGL_APIENTRY *glShaderSource)(WebGlUint shader, WebGlSizei count, const char *const *string, const WebGlInt *length);
    void            (WEBGL_APIENTRY *glCompileShader)(WebGlUint shader);
    void            (WEBGL_APIENTRY *glGetShaderiv)(WebGlUint shader, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetShaderInfoLog)(WebGlUint shader, WebGlSizei bufsize, WebGlSizei *length, char *infolog);
    void            (WEBGL_APIENTRY *glGetShaderSource)(WebGlUint shader, WebGlSizei bufsize, WebGlSizei *length, char *source);
    void            (WEBGL_APIENTRY *glGetShaderPrecisionFormat)(WebGlEnum shadertype, WebGlEnum precisiontype, WebGlInt *range, WebGlInt *precision);
    WebGlBoolean    (WEBGL_APIENTRY *glIsShader)(WebGlUint shader);

    WebGlUint       (WEBGL_APIENTRY *glCreateProgram)(void);
    void            (WEBGL_APIENTRY *glDeleteProgram)(WebGlUint program);
    void            (WEBGL_APIENTRY *glAttachShader)(WebGlUint program, WebGlUint shader);
    void            (WEBGL_APIENTRY *glDetachShader)(WebGlUint program, WebGlUint shader);
    void            (WEBGL_APIENTRY *glLinkProgram)(WebGlUint program);
    void            (WEBGL_APIENTRY *glValidateProgram)(WebGlUint program);
    void            (WEBGL_APIENTRY *glUseProgram)(WebGlUint program);
    void            (WEBGL_APIENTRY *glGetProgramiv)(WebGlUint program, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetProgramInfoLog)(WebGlUint program, WebGlSizei bufsize, WebGlSizei *length, char *infolog);
    void            (WEBGL_APIENTRY *glGetAttachedShaders)(WebGlUint program, WebGlSizei maxcount, WebGlSizei *count, WebGlUint *shaders);
    WebGlBoolean    (WEBGL_APIENTRY *glIsProgram)(WebGlUint program);
    void            (WEBGL_APIENTRY *glBindAttribLocation)(WebGlUint program, WebGlUint index, const char *name);
    void            (WEBGL_APIENTRY *glGetActiveAttrib)(WebGlUint program, WebGlUint index, WebGlSizei bufsize, WebGlSizei *length, WebGlInt *size, WebGlEnum *type, char *name);
    WebGlInt        (WEBGL_APIENTRY *glGetAttribLocation)(WebGlUint program, const char *name);
    void            (WEBGL_APIENTRY *glGetActiveUniform)(WebGlUint program, WebGlUint index, WebGlSizei bufsize, WebGlSizei *length, WebGlInt *size, WebGlEnum *type, char *name);
    WebGlInt        (WEBGL_APIENTRY *glGetUniformLocation)(WebGlUint program, const char *name);
    void            (WEBGL_APIENTRY *glGetUniformfv)(WebGlUint program, WebGlInt location, WebGlFloat *params);
    void            (WEBGL_APIENTRY *glGetUniformiv)(WebGlUint program, WebGlInt location, WebGlInt *params);

    void            (WEBGL_APIENTRY *glUniform1f)(WebGlInt loc, WebGlFloat v0);
    void            (WEBGL_APIENTRY *glUniform2f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1);
    void            (WEBGL_APIENTRY *glUniform3f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1, WebGlFloat v2);
    void            (WEBGL_APIENTRY *glUniform4f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1, WebGlFloat v2, WebGlFloat v3);
    void            (WEBGL_APIENTRY *glUniform1i)(WebGlInt loc, WebGlInt v0);
    void            (WEBGL_APIENTRY *glUniform2i)(WebGlInt loc, WebGlInt v0, WebGlInt v1);
    void            (WEBGL_APIENTRY *glUniform3i)(WebGlInt loc, WebGlInt v0, WebGlInt v1, WebGlInt v2);
    void            (WEBGL_APIENTRY *glUniform4i)(WebGlInt loc, WebGlInt v0, WebGlInt v1, WebGlInt v2, WebGlInt v3);
    void            (WEBGL_APIENTRY *glUniform1fv)(WebGlInt loc, WebGlSizei count, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniform2fv)(WebGlInt loc, WebGlSizei count, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniform3fv)(WebGlInt loc, WebGlSizei count, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniform4fv)(WebGlInt loc, WebGlSizei count, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniform1iv)(WebGlInt loc, WebGlSizei count, const WebGlInt *value);
    void            (WEBGL_APIENTRY *glUniform2iv)(WebGlInt loc, WebGlSizei count, const WebGlInt *value);
    void            (WEBGL_APIENTRY *glUniform3iv)(WebGlInt loc, WebGlSizei count, const WebGlInt *value);
    void            (WEBGL_APIENTRY *glUniform4iv)(WebGlInt loc, WebGlSizei count, const WebGlInt *value);
    void            (WEBGL_APIENTRY *glUniformMatrix2fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix3fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix4fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);

    void            (WEBGL_APIENTRY *glGenTextures)(WebGlSizei n, WebGlUint *textures);
    void            (WEBGL_APIENTRY *glDeleteTextures)(WebGlSizei n, const WebGlUint *textures);
    void            (WEBGL_APIENTRY *glActiveTexture)(WebGlEnum texture);
    void            (WEBGL_APIENTRY *glBindTexture)(WebGlEnum target, WebGlUint texture);
    WebGlBoolean    (WEBGL_APIENTRY *glIsTexture)(WebGlUint texture);
    void            (WEBGL_APIENTRY *glTexImage2D)(WebGlEnum target, WebGlInt level, WebGlInt internalformat, WebGlSizei w, WebGlSizei h, WebGlInt border, WebGlEnum format, WebGlEnum type, const void *pixels);
    void            (WEBGL_APIENTRY *glTexSubImage2D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlSizei w, WebGlSizei h, WebGlEnum format, WebGlEnum type, const void *pixels);
    void            (WEBGL_APIENTRY *glCopyTexImage2D)(WebGlEnum target, WebGlInt level, WebGlEnum internalformat, WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h, WebGlInt border);
    void            (WEBGL_APIENTRY *glCopyTexSubImage2D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glCompressedTexImage2D)(WebGlEnum target, WebGlInt level, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h, WebGlInt border, WebGlSizei imageSize, const void *data);
    void            (WEBGL_APIENTRY *glCompressedTexSubImage2D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlSizei w, WebGlSizei h, WebGlEnum format, WebGlSizei imageSize, const void *data);
    void            (WEBGL_APIENTRY *glTexParameteri)(WebGlEnum target, WebGlEnum pname, WebGlInt param);
    void            (WEBGL_APIENTRY *glTexParameterf)(WebGlEnum target, WebGlEnum pname, WebGlFloat param);
    void            (WEBGL_APIENTRY *glGetTexParameteriv)(WebGlEnum target, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetTexParameterfv)(WebGlEnum target, WebGlEnum pname, WebGlFloat *params);
    void            (WEBGL_APIENTRY *glGenerateMipmap)(WebGlEnum target);

    void            (WEBGL_APIENTRY *glEnableVertexAttribArray)(WebGlUint index);
    void            (WEBGL_APIENTRY *glDisableVertexAttribArray)(WebGlUint index);
    void            (WEBGL_APIENTRY *glVertexAttribPointer)(WebGlUint index, WebGlInt size, WebGlEnum type, WebGlBoolean normalized, WebGlSizei stride, const void *pointer);
    void            (WEBGL_APIENTRY *glVertexAttrib1f)(WebGlUint index, WebGlFloat x);
    void            (WEBGL_APIENTRY *glVertexAttrib2f)(WebGlUint index, WebGlFloat x, WebGlFloat y);
    void            (WEBGL_APIENTRY *glVertexAttrib3f)(WebGlUint index, WebGlFloat x, WebGlFloat y, WebGlFloat z);
    void            (WEBGL_APIENTRY *glVertexAttrib4f)(WebGlUint index, WebGlFloat x, WebGlFloat y, WebGlFloat z, WebGlFloat w);
    void            (WEBGL_APIENTRY *glVertexAttrib1fv)(WebGlUint index, const WebGlFloat *v);
    void            (WEBGL_APIENTRY *glVertexAttrib2fv)(WebGlUint index, const WebGlFloat *v);
    void            (WEBGL_APIENTRY *glVertexAttrib3fv)(WebGlUint index, const WebGlFloat *v);
    void            (WEBGL_APIENTRY *glVertexAttrib4fv)(WebGlUint index, const WebGlFloat *v);
    void            (WEBGL_APIENTRY *glGetVertexAttribfv)(WebGlUint index, WebGlEnum pname, WebGlFloat *params);
    void            (WEBGL_APIENTRY *glGetVertexAttribiv)(WebGlUint index, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetVertexAttribPointerv)(WebGlUint index, WebGlEnum pname, void **pointer);

    void            (WEBGL_APIENTRY *glGenFramebuffers)(WebGlSizei n, WebGlUint *fbos);
    void            (WEBGL_APIENTRY *glDeleteFramebuffers)(WebGlSizei n, const WebGlUint *fbos);
    void            (WEBGL_APIENTRY *glBindFramebuffer)(WebGlEnum target, WebGlUint fbo);
    WebGlBoolean    (WEBGL_APIENTRY *glIsFramebuffer)(WebGlUint framebuffer);
    void            (WEBGL_APIENTRY *glFramebufferTexture2D)(WebGlEnum target, WebGlEnum attachment, WebGlEnum textarget, WebGlUint tex, WebGlInt level);
    void            (WEBGL_APIENTRY *glFramebufferRenderbuffer)(WebGlEnum target, WebGlEnum attachment, WebGlEnum rbotarget, WebGlUint rbo);
    WebGlEnum       (WEBGL_APIENTRY *glCheckFramebufferStatus)(WebGlEnum target);
    void            (WEBGL_APIENTRY *glGetFramebufferAttachmentParameteriv)(WebGlEnum target, WebGlEnum attachment, WebGlEnum pname, WebGlInt *params);

    void            (WEBGL_APIENTRY *glGenRenderbuffers)(WebGlSizei n, WebGlUint *rbos);
    void            (WEBGL_APIENTRY *glDeleteRenderbuffers)(WebGlSizei n, const WebGlUint *rbos);
    void            (WEBGL_APIENTRY *glBindRenderbuffer)(WebGlEnum target, WebGlUint rbo);
    WebGlBoolean    (WEBGL_APIENTRY *glIsRenderbuffer)(WebGlUint renderbuffer);
    void            (WEBGL_APIENTRY *glRenderbufferStorage)(WebGlEnum target, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glGetRenderbufferParameteriv)(WebGlEnum target, WebGlEnum pname, WebGlInt *params);

    void            (WEBGL_APIENTRY *glDrawArrays)(WebGlEnum mode, WebGlInt first, WebGlSizei count);
    void            (WEBGL_APIENTRY *glDrawElements)(WebGlEnum mode, WebGlSizei count, WebGlEnum type, const void *indices);
    void            (WEBGL_APIENTRY *glReadPixels)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h, WebGlEnum format, WebGlEnum type, void *pixels);

    // ---- Optional GLES 3.0 (WebGL 2.0) entry points ------------------------
    const uint8_t  *(WEBGL_APIENTRY *glGetStringi)(WebGlEnum name, WebGlUint index);
    void            (WEBGL_APIENTRY *glGetInteger64v)(WebGlEnum pname, WebGlInt64 *data);
    void            (WEBGL_APIENTRY *glGetIntegeri_v)(WebGlEnum target, WebGlUint index, WebGlInt *data);
    void            (WEBGL_APIENTRY *glGetInteger64i_v)(WebGlEnum target, WebGlUint index, WebGlInt64 *data);
    void            (WEBGL_APIENTRY *glGetInternalformativ)(WebGlEnum target, WebGlEnum internalformat, WebGlEnum pname, WebGlSizei bufSize, WebGlInt *params);

    void            (WEBGL_APIENTRY *glBindBufferBase)(WebGlEnum target, WebGlUint index, WebGlUint buffer);
    void            (WEBGL_APIENTRY *glBindBufferRange)(WebGlEnum target, WebGlUint index, WebGlUint buffer, WebGlIntptr offset, WebGlSizeiptr size);
    void            (WEBGL_APIENTRY *glCopyBufferSubData)(WebGlEnum readTarget, WebGlEnum writeTarget, WebGlIntptr readOffset, WebGlIntptr writeOffset, WebGlSizeiptr size);
    void           *(WEBGL_APIENTRY *glMapBufferRange)(WebGlEnum target, WebGlIntptr offset, WebGlSizeiptr length, WebGlBitfield access);
    WebGlBoolean    (WEBGL_APIENTRY *glUnmapBuffer)(WebGlEnum target);

    void            (WEBGL_APIENTRY *glGenVertexArrays)(WebGlSizei n, WebGlUint *arrays);
    void            (WEBGL_APIENTRY *glDeleteVertexArrays)(WebGlSizei n, const WebGlUint *arrays);
    void            (WEBGL_APIENTRY *glBindVertexArray)(WebGlUint array);
    WebGlBoolean    (WEBGL_APIENTRY *glIsVertexArray)(WebGlUint array);
    void            (WEBGL_APIENTRY *glVertexAttribIPointer)(WebGlUint index, WebGlInt size, WebGlEnum type, WebGlSizei stride, const void *pointer);
    void            (WEBGL_APIENTRY *glVertexAttribDivisor)(WebGlUint index, WebGlUint divisor);
    void            (WEBGL_APIENTRY *glVertexAttribI4i)(WebGlUint index, WebGlInt x, WebGlInt y, WebGlInt z, WebGlInt w);
    void            (WEBGL_APIENTRY *glVertexAttribI4ui)(WebGlUint index, WebGlUint x, WebGlUint y, WebGlUint z, WebGlUint w);
    void            (WEBGL_APIENTRY *glVertexAttribI4iv)(WebGlUint index, const WebGlInt *v);
    void            (WEBGL_APIENTRY *glVertexAttribI4uiv)(WebGlUint index, const WebGlUint *v);
    void            (WEBGL_APIENTRY *glGetVertexAttribIiv)(WebGlUint index, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetVertexAttribIuiv)(WebGlUint index, WebGlEnum pname, WebGlUint *params);

    void            (WEBGL_APIENTRY *glDrawArraysInstanced)(WebGlEnum mode, WebGlInt first, WebGlSizei count, WebGlSizei instancecount);
    void            (WEBGL_APIENTRY *glDrawElementsInstanced)(WebGlEnum mode, WebGlSizei count, WebGlEnum type, const void *indices, WebGlSizei instancecount);
    void            (WEBGL_APIENTRY *glDrawRangeElements)(WebGlEnum mode, WebGlUint start, WebGlUint end, WebGlSizei count, WebGlEnum type, const void *indices);

    void            (WEBGL_APIENTRY *glUniform1ui)(WebGlInt loc, WebGlUint v0);
    void            (WEBGL_APIENTRY *glUniform2ui)(WebGlInt loc, WebGlUint v0, WebGlUint v1);
    void            (WEBGL_APIENTRY *glUniform3ui)(WebGlInt loc, WebGlUint v0, WebGlUint v1, WebGlUint v2);
    void            (WEBGL_APIENTRY *glUniform4ui)(WebGlInt loc, WebGlUint v0, WebGlUint v1, WebGlUint v2, WebGlUint v3);
    void            (WEBGL_APIENTRY *glUniform1uiv)(WebGlInt loc, WebGlSizei count, const WebGlUint *value);
    void            (WEBGL_APIENTRY *glUniform2uiv)(WebGlInt loc, WebGlSizei count, const WebGlUint *value);
    void            (WEBGL_APIENTRY *glUniform3uiv)(WebGlInt loc, WebGlSizei count, const WebGlUint *value);
    void            (WEBGL_APIENTRY *glUniform4uiv)(WebGlInt loc, WebGlSizei count, const WebGlUint *value);
    void            (WEBGL_APIENTRY *glUniformMatrix2x3fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix3x2fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix2x4fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix4x2fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix3x4fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glUniformMatrix4x3fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glGetUniformuiv)(WebGlUint program, WebGlInt location, WebGlUint *params);
    void            (WEBGL_APIENTRY *glGetUniformIndices)(WebGlUint program, WebGlSizei uniformCount, const char *const *uniformNames, WebGlUint *uniformIndices);
    void            (WEBGL_APIENTRY *glGetActiveUniformsiv)(WebGlUint program, WebGlSizei uniformCount, const WebGlUint *uniformIndices, WebGlEnum pname, WebGlInt *params);
    WebGlUint       (WEBGL_APIENTRY *glGetUniformBlockIndex)(WebGlUint program, const char *uniformBlockName);
    void            (WEBGL_APIENTRY *glGetActiveUniformBlockiv)(WebGlUint program, WebGlUint uniformBlockIndex, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetActiveUniformBlockName)(WebGlUint program, WebGlUint uniformBlockIndex, WebGlSizei bufSize, WebGlSizei *length, char *uniformBlockName);
    void            (WEBGL_APIENTRY *glUniformBlockBinding)(WebGlUint program, WebGlUint uniformBlockIndex, WebGlUint uniformBlockBinding);
    WebGlInt        (WEBGL_APIENTRY *glGetFragDataLocation)(WebGlUint program, const char *name);

    void            (WEBGL_APIENTRY *glTexStorage2D)(WebGlEnum target, WebGlSizei levels, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glTexStorage3D)(WebGlEnum target, WebGlSizei levels, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h, WebGlSizei d);
    void            (WEBGL_APIENTRY *glTexImage3D)(WebGlEnum target, WebGlInt level, WebGlInt internalformat, WebGlSizei w, WebGlSizei h, WebGlSizei d, WebGlInt border, WebGlEnum format, WebGlEnum type, const void *pixels);
    void            (WEBGL_APIENTRY *glTexSubImage3D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlInt zoff, WebGlSizei w, WebGlSizei h, WebGlSizei d, WebGlEnum format, WebGlEnum type, const void *pixels);
    void            (WEBGL_APIENTRY *glCopyTexSubImage3D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlInt zoff, WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glCompressedTexImage3D)(WebGlEnum target, WebGlInt level, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h, WebGlSizei d, WebGlInt border, WebGlSizei imageSize, const void *data);
    void            (WEBGL_APIENTRY *glCompressedTexSubImage3D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlInt zoff, WebGlSizei w, WebGlSizei h, WebGlSizei d, WebGlEnum format, WebGlSizei imageSize, const void *data);

    void            (WEBGL_APIENTRY *glGenSamplers)(WebGlSizei n, WebGlUint *samplers);
    void            (WEBGL_APIENTRY *glDeleteSamplers)(WebGlSizei n, const WebGlUint *samplers);
    void            (WEBGL_APIENTRY *glBindSampler)(WebGlUint unit, WebGlUint sampler);
    WebGlBoolean    (WEBGL_APIENTRY *glIsSampler)(WebGlUint sampler);
    void            (WEBGL_APIENTRY *glSamplerParameteri)(WebGlUint sampler, WebGlEnum pname, WebGlInt param);
    void            (WEBGL_APIENTRY *glSamplerParameterf)(WebGlUint sampler, WebGlEnum pname, WebGlFloat param);
    void            (WEBGL_APIENTRY *glGetSamplerParameteriv)(WebGlUint sampler, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetSamplerParameterfv)(WebGlUint sampler, WebGlEnum pname, WebGlFloat *params);

    void            (WEBGL_APIENTRY *glRenderbufferStorageMultisample)(WebGlEnum target, WebGlSizei samples, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h);
    void            (WEBGL_APIENTRY *glFramebufferTextureLayer)(WebGlEnum target, WebGlEnum attachment, WebGlUint texture, WebGlInt level, WebGlInt layer);
    void            (WEBGL_APIENTRY *glBlitFramebuffer)(WebGlInt srcX0, WebGlInt srcY0, WebGlInt srcX1, WebGlInt srcY1, WebGlInt dstX0, WebGlInt dstY0, WebGlInt dstX1, WebGlInt dstY1, WebGlBitfield mask, WebGlEnum filter);
    void            (WEBGL_APIENTRY *glDrawBuffers)(WebGlSizei n, const WebGlEnum *bufs);
    void            (WEBGL_APIENTRY *glReadBuffer)(WebGlEnum src);
    void            (WEBGL_APIENTRY *glClearBufferfv)(WebGlEnum buffer, WebGlInt drawbuffer, const WebGlFloat *value);
    void            (WEBGL_APIENTRY *glClearBufferiv)(WebGlEnum buffer, WebGlInt drawbuffer, const WebGlInt *value);
    void            (WEBGL_APIENTRY *glClearBufferuiv)(WebGlEnum buffer, WebGlInt drawbuffer, const WebGlUint *value);
    void            (WEBGL_APIENTRY *glClearBufferfi)(WebGlEnum buffer, WebGlInt drawbuffer, WebGlFloat depth, WebGlInt stencil);
    void            (WEBGL_APIENTRY *glInvalidateFramebuffer)(WebGlEnum target, WebGlSizei numAttachments, const WebGlEnum *attachments);
    void            (WEBGL_APIENTRY *glInvalidateSubFramebuffer)(WebGlEnum target, WebGlSizei numAttachments, const WebGlEnum *attachments, WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);

    void            (WEBGL_APIENTRY *glGenQueries)(WebGlSizei n, WebGlUint *ids);
    void            (WEBGL_APIENTRY *glDeleteQueries)(WebGlSizei n, const WebGlUint *ids);
    WebGlBoolean    (WEBGL_APIENTRY *glIsQuery)(WebGlUint id);
    void            (WEBGL_APIENTRY *glBeginQuery)(WebGlEnum target, WebGlUint id);
    void            (WEBGL_APIENTRY *glEndQuery)(WebGlEnum target);
    void            (WEBGL_APIENTRY *glGetQueryiv)(WebGlEnum target, WebGlEnum pname, WebGlInt *params);
    void            (WEBGL_APIENTRY *glGetQueryObjectuiv)(WebGlUint id, WebGlEnum pname, WebGlUint *params);

    WebGlSync       (WEBGL_APIENTRY *glFenceSync)(WebGlEnum condition, WebGlBitfield flags);
    WebGlBoolean    (WEBGL_APIENTRY *glIsSync)(WebGlSync sync);
    void            (WEBGL_APIENTRY *glDeleteSync)(WebGlSync sync);
    WebGlEnum       (WEBGL_APIENTRY *glClientWaitSync)(WebGlSync sync, WebGlBitfield flags, WebGlUint64 timeout);
    void            (WEBGL_APIENTRY *glWaitSync)(WebGlSync sync, WebGlBitfield flags, WebGlUint64 timeout);
    void            (WEBGL_APIENTRY *glGetSynciv)(WebGlSync sync, WebGlEnum pname, WebGlSizei bufSize, WebGlSizei *length, WebGlInt *values);

    void            (WEBGL_APIENTRY *glGenTransformFeedbacks)(WebGlSizei n, WebGlUint *ids);
    void            (WEBGL_APIENTRY *glDeleteTransformFeedbacks)(WebGlSizei n, const WebGlUint *ids);
    void            (WEBGL_APIENTRY *glBindTransformFeedback)(WebGlEnum target, WebGlUint id);
    WebGlBoolean    (WEBGL_APIENTRY *glIsTransformFeedback)(WebGlUint id);
    void            (WEBGL_APIENTRY *glBeginTransformFeedback)(WebGlEnum primitiveMode);
    void            (WEBGL_APIENTRY *glEndTransformFeedback)(void);
    void            (WEBGL_APIENTRY *glPauseTransformFeedback)(void);
    void            (WEBGL_APIENTRY *glResumeTransformFeedback)(void);
    void            (WEBGL_APIENTRY *glTransformFeedbackVaryings)(WebGlUint program, WebGlSizei count, const char *const *varyings, WebGlEnum bufferMode);
    void            (WEBGL_APIENTRY *glGetTransformFeedbackVarying)(WebGlUint program, WebGlUint index, WebGlSizei bufSize, WebGlSizei *length, WebGlSizei *size, WebGlEnum *type, char *name);

    // ---- Optional GLES / ANGLE / WebGL extension entry points --------------
    void            (WEBGL_APIENTRY *glRequestExtensionANGLE)(const char *name);
    void            (WEBGL_APIENTRY *glQueryCounterEXT)(WebGlUint id, WebGlEnum target);
    void            (WEBGL_APIENTRY *glGetQueryObjectui64vEXT)(WebGlUint id, WebGlEnum pname, WebGlUint64 *params);
    void            (WEBGL_APIENTRY *glMultiDrawArraysANGLE)(WebGlEnum mode, const WebGlInt *firsts, const WebGlSizei *counts, WebGlSizei drawcount);
    void            (WEBGL_APIENTRY *glMultiDrawElementsANGLE)(WebGlEnum mode, const WebGlSizei *counts, WebGlEnum type, const void *const *indices, WebGlSizei drawcount);
    void            (WEBGL_APIENTRY *glMultiDrawArraysInstancedANGLE)(WebGlEnum mode, const WebGlInt *firsts, const WebGlSizei *counts, const WebGlSizei *instanceCounts, WebGlSizei drawcount);
    void            (WEBGL_APIENTRY *glMultiDrawElementsInstancedANGLE)(WebGlEnum mode, const WebGlSizei *counts, WebGlEnum type, const void *const *indices, const WebGlSizei *instanceCounts, WebGlSizei drawcount);
    void            (WEBGL_APIENTRY *glGenVertexArraysOES)(WebGlSizei n, WebGlUint *arrays);
    void            (WEBGL_APIENTRY *glDeleteVertexArraysOES)(WebGlSizei n, const WebGlUint *arrays);
    void            (WEBGL_APIENTRY *glBindVertexArrayOES)(WebGlUint array);
    WebGlBoolean    (WEBGL_APIENTRY *glIsVertexArrayOES)(WebGlUint array);
    void            (WEBGL_APIENTRY *glVertexAttribDivisorANGLE)(WebGlUint index, WebGlUint divisor);
    void            (WEBGL_APIENTRY *glDrawArraysInstancedANGLE)(WebGlEnum mode, WebGlInt first, WebGlSizei count, WebGlSizei primcount);
    void            (WEBGL_APIENTRY *glDrawElementsInstancedANGLE)(WebGlEnum mode, WebGlSizei count, WebGlEnum type, const void *indices, WebGlSizei primcount);
} WebGlGlesApi;

// ============================================================================
// Context pool & deterministic software backend state
// ============================================================================

#define WEBGL_MAX_CONTEXTS        16u
#define WEBGL_MAX_PATH_BYTES      4096u
#define WEBGL_MAX_NAME_BYTES      1024u
#define WEBGL_MAX_SW_BUFFERS      1024u
#define WEBGL_MAX_SW_TEXTURES     1024u
#define WEBGL_MAX_SW_SHADERS      512u
#define WEBGL_MAX_SW_PROGRAMS     256u
#define WEBGL_MAX_SW_VAOS         512u
#define WEBGL_MAX_SW_FBOS         256u
#define WEBGL_MAX_SW_RBOS         256u
#define WEBGL_MAX_SW_SAMPLERS     256u
#define WEBGL_MAX_SW_QUERIES      128u
#define WEBGL_MAX_SW_SYNCS        128u
#define WEBGL_MAX_SW_TFBS         64u
#define WEBGL_MAX_SW_SRC_BYTES    (256u * 1024u)
#define WEBGL_MAX_FB_BYTES        (256u * 1024u * 1024u)
#define WEBGL_MAX_TF_VARYINGS     16u
#define WEBGL_MAX_TF_NAME_BYTES   64u

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  usage;
    uint8_t  *data;
    size_t    byte_len;
} SwBuffer;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  target;
    uint32_t  width;
    uint32_t  height;
    uint32_t  depth;
    uint32_t  internal_format;
    int32_t   min_filter;
    int32_t   mag_filter;
    int32_t   wrap_s;
    int32_t   wrap_t;
    int32_t   wrap_r;
    int32_t   base_level;
    int32_t   max_level;
    float     min_lod;
    float     max_lod;
    int32_t   compare_mode;
    int32_t   compare_func;
    float     max_anisotropy;
    int       immutable;
    uint32_t  levels;
    uint8_t  *rgba;
    size_t    rgba_bytes;
} SwTexture;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  shader_type;
    char     *source;
    size_t    source_len;
    int       compiled;
    int       compile_ok;
    char      info_log[256];
} SwShader;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  vs_id;
    uint32_t  fs_id;
    int       linked;
    int       link_ok;
    int       validate_ok;
    uint32_t  tf_mode;
    uint32_t  tf_varying_count;
    char      tf_varyings[WEBGL_MAX_TF_VARYINGS][WEBGL_MAX_TF_NAME_BYTES];
    char      info_log[256];
    int32_t   sampler_locs[32];
    int32_t   sampler_units[32];
    uint32_t  sampler_count;
} SwProgram;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  ebo_id;
} SwVao;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  color_attachments[16];
    int       color_is_rbo[16];
    uint32_t  depth_att;
    int       depth_is_rbo;
    uint32_t  stencil_att;
    int       stencil_is_rbo;
    uint32_t  depth_stencil_att;
    int       depth_stencil_is_rbo;
    uint32_t  draw_buffers[16];
    uint32_t  read_buffer;
} SwFbo;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  internal_format;
    uint32_t  width;
    uint32_t  height;
    uint32_t  samples;
} SwRbo;

typedef struct {
    int       active;
    uint32_t  id;
    int32_t   min_filter;
    int32_t   mag_filter;
    int32_t   wrap_s;
    int32_t   wrap_t;
    int32_t   wrap_r;
    float     min_lod;
    float     max_lod;
    int32_t   compare_mode;
    int32_t   compare_func;
    float     max_anisotropy;
} SwSampler;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  target;
    int       begun;
    int       available;
    uint32_t  result;
    uint64_t  result_u64;
} SwQuery;

typedef struct {
    int       active;
    uint32_t  id;
    WebGlSync native_sync;
    uint32_t  condition;
    uint32_t  flags;
    uint32_t  status;
} SwSync;

typedef struct {
    int       active;
    uint32_t  id;
    int       tf_active;
    int       paused;
    uint32_t  mode;
} SwTfb;

typedef struct {
    int             active;
    uint32_t        generation;
    int32_t         backend_kind;
    uint32_t        webgl_version;
    uint32_t        width;
    uint32_t        height;
    uint32_t        attr_flags;
    int32_t         requested_platform;
    uint64_t        max_vram_bytes;

    // ANGLE/EGL state
    WebGlLibHandle  egl_lib;
    WebGlLibHandle  gles_lib;
    WebGlEglApi     egl;
    WebGlGlesApi    gl;
    WebGlEglDisplay egl_dpy;
    WebGlEglSurface egl_surf;
    WebGlEglContext egl_ctx;
    WebGlUint       default_fbo;
    WebGlUint       default_color_tex;
    WebGlUint       default_depth_rbo;
    WebGlUint       default_msaa_fbo;
    WebGlUint       default_msaa_color_rbo;
    WebGlUint       default_msaa_depth_rbo;
    int             default_msaa_active;
    int32_t         default_msaa_samples;
    int             angle_webgl_compat;
    int             angle_robust_init;
    int             angle_robust_access;

    // Tracked bindings & pipeline/pixel-store state (shared with SoftwareNull)
    uint8_t        *sw_rgba;
    size_t          sw_rgba_bytes;
    float           clear_r;
    float           clear_g;
    float           clear_b;
    float           clear_a;
    float           clear_depth;
    int32_t         clear_stencil;
    int             color_mask[4];
    int             depth_mask;
    uint32_t        stencil_mask_front;
    uint32_t        stencil_mask_back;
    int             scissor_enabled;
    int             rasterizer_discard;
    int32_t         scissor_x;
    int32_t         scissor_y;
    int32_t         scissor_w;
    int32_t         scissor_h;
    int32_t         viewport_x;
    int32_t         viewport_y;
    int32_t         viewport_w;
    int32_t         viewport_h;
    int32_t         pack_alignment;
    int32_t         pack_row_length;
    int32_t         pack_skip_pixels;
    int32_t         pack_skip_rows;
    int32_t         unpack_alignment;
    int32_t         unpack_row_length;
    int32_t         unpack_skip_pixels;
    int32_t         unpack_skip_rows;
    int32_t         unpack_image_height;
    int32_t         unpack_skip_images;
    int             unpack_flip_y;
    int             unpack_premultiply_alpha;

    uint32_t        next_sw_id;
    uint32_t        active_tex_unit;
    uint32_t        bound_array_buf;
    uint32_t        bound_element_buf;
    uint32_t        bound_uniform_buf;
    uint32_t        bound_copy_read_buf;
    uint32_t        bound_copy_write_buf;
    uint32_t        bound_pixel_pack_buf;
    uint32_t        bound_pixel_unpack_buf;
    uint32_t        bound_tfb_buf;
    uint32_t        bound_draw_fbo;
    uint32_t        bound_read_fbo;
    uint32_t        bound_rbo;
    uint32_t        bound_vao;
    uint32_t        bound_program;
    uint32_t        bound_tfb;
    uint32_t        bound_tex_2d[32];
    uint32_t        bound_tex_cube[32];
    uint32_t        bound_tex_3d[32];
    uint32_t        bound_tex_2d_array[32];
    uint32_t        bound_samplers[32];

    // Heap-allocated resource tables (sw_syncs also backs ANGLE GLsync handles)
    SwBuffer       *sw_buffers;
    SwTexture      *sw_textures;
    SwShader       *sw_shaders;
    SwProgram      *sw_programs;
    SwVao          *sw_vaos;
    SwFbo          *sw_fbos;
    SwRbo          *sw_rbos;
    SwSampler      *sw_samplers;
    SwQuery        *sw_queries;
    SwSync         *sw_syncs;
    SwTfb          *sw_tfbs;
} BridgeCtx;

// ============================================================================
// Internal helper prototypes (defined in shim/angle_bridge.c)
// ============================================================================

BridgeCtx *webgl_internal_lookup_ctx(uint32_t handle);
int        webgl_internal_is_angle_ctx(const BridgeCtx *c);
WebGlUint  webgl_internal_default_draw_fbo(const BridgeCtx *c);
WebGlUint  webgl_internal_default_read_fbo(const BridgeCtx *c);
void       webgl_internal_resolve_default_fbo(BridgeCtx *c);
uint8_t   *webgl_internal_prepare_unpack_pixels_ex(
    const BridgeCtx *c,
    uint32_t         width,
    uint32_t         height,
    uint32_t         depth,
    uint32_t         format,
    uint32_t         pixel_type,
    const uint8_t   *src,
    size_t           src_len,
    int              is_3d,
    int             *out_allocated
);
uint8_t   *webgl_internal_prepare_unpack_pixels(
    const BridgeCtx *c,
    uint32_t         width,
    uint32_t         height,
    uint32_t         depth,
    uint32_t         format,
    uint32_t         pixel_type,
    const uint8_t   *src,
    size_t           src_len,
    int             *out_allocated
);
void       webgl_internal_push_tight_unpack(const BridgeCtx *c, int is_3d);
void       webgl_internal_pop_tight_unpack(const BridgeCtx *c, int is_3d);

int        webgl_internal_bytes_ro_valid(WebGlBytesRo s);
int        webgl_internal_bytes_rw_valid(WebGlBytesRw s);
int        webgl_internal_floats_ro_valid(WebGlFloatsRo s);
int        webgl_internal_floats_rw_valid(WebGlFloatsRw s);
int        webgl_internal_ints_ro_valid(WebGlIntsRo s);
int        webgl_internal_ints_rw_valid(WebGlIntsRw s);
int        webgl_internal_uints_ro_valid(WebGlUintsRo s);
int        webgl_internal_uints_rw_valid(WebGlUintsRw s);
int        webgl_internal_i64s_rw_valid(WebGlI64sRw s);

int        webgl_internal_copy_cstr_bounded(WebGlBytesRo src, char *dst, size_t cap);
int        webgl_internal_copy_str_to_slice(const char *msg, WebGlBytesRw dst);
int        webgl_internal_calc_rgba_bytes(uint32_t w, uint32_t h, size_t *out_bytes);
uint8_t    webgl_internal_float_to_u8(float v);
size_t     webgl_internal_tex_bpp(uint32_t format, uint32_t pixel_type);
int        webgl_internal_source_contains_ident(const char *src, size_t src_len, const char *name, size_t name_len);
int32_t    webgl_internal_sw_hash_location(const char *name, size_t len);

SwBuffer  *webgl_internal_sw_find_buffer(BridgeCtx *c, uint32_t id);
SwBuffer  *webgl_internal_sw_bound_buffer(BridgeCtx *c, uint32_t target);
SwTexture *webgl_internal_sw_find_texture(BridgeCtx *c, uint32_t id);
SwTexture *webgl_internal_sw_bound_texture(BridgeCtx *c, uint32_t target);
SwShader  *webgl_internal_sw_find_shader(BridgeCtx *c, uint32_t id);
SwProgram *webgl_internal_sw_find_program(BridgeCtx *c, uint32_t id);
SwVao     *webgl_internal_sw_find_vao(BridgeCtx *c, uint32_t id);
SwFbo     *webgl_internal_sw_find_fbo(BridgeCtx *c, uint32_t id);
SwRbo     *webgl_internal_sw_find_rbo(BridgeCtx *c, uint32_t id);
SwSampler *webgl_internal_sw_find_sampler(BridgeCtx *c, uint32_t id);
SwQuery   *webgl_internal_sw_find_query(BridgeCtx *c, uint32_t id);
SwSync    *webgl_internal_sw_find_sync(BridgeCtx *c, uint32_t id);
SwTfb     *webgl_internal_sw_find_tfb(BridgeCtx *c, uint32_t id);

SwQuery   *webgl_internal_sw_alloc_query(BridgeCtx *c, uint32_t *out_id);
SwSync    *webgl_internal_sw_alloc_sync(BridgeCtx *c, uint32_t *out_id);
SwTfb     *webgl_internal_sw_alloc_tfb(BridgeCtx *c, uint32_t *out_id);

#endif // GOOSE_WEBGL_ANGLE_BRIDGE_INTERNAL_H
