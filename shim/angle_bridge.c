// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/angle_bridge.c - C11 dynamic ANGLE (EGL + OpenGL ES 3.0/2.0) bridge
// with automatic deterministic software/null fallback for goose-webgl.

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

#define WEBGL_EGL_FALSE                 0u
#define WEBGL_EGL_TRUE                  1u
#define WEBGL_EGL_NO_DISPLAY            ((WebGlEglDisplay)0)
#define WEBGL_EGL_NO_SURFACE            ((WebGlEglSurface)0)
#define WEBGL_EGL_NO_CONTEXT            ((WebGlEglContext)0)
#define WEBGL_EGL_DEFAULT_DISPLAY       ((WebGlEglNativeDisplay)0)

#define WEBGL_EGL_NONE                  0x3038
#define WEBGL_EGL_RED_SIZE              0x3024
#define WEBGL_EGL_GREEN_SIZE            0x3023
#define WEBGL_EGL_BLUE_SIZE             0x3022
#define WEBGL_EGL_ALPHA_SIZE            0x3021
#define WEBGL_EGL_DEPTH_SIZE            0x3025
#define WEBGL_EGL_STENCIL_SIZE          0x3026
#define WEBGL_EGL_SURFACE_TYPE          0x3033
#define WEBGL_EGL_RENDERABLE_TYPE       0x3040
#define WEBGL_EGL_PBUFFER_BIT           0x0001
#define WEBGL_EGL_OPENGL_ES2_BIT        0x0004
#define WEBGL_EGL_OPENGL_ES3_BIT        0x0040
#define WEBGL_EGL_WIDTH                 0x3057
#define WEBGL_EGL_HEIGHT                0x3056
#define WEBGL_EGL_OPENGL_ES_API         0x30A0u
#define WEBGL_EGL_CONTEXT_CLIENT_VERSION 0x3098

#define WEBGL_GL_NO_ERROR                           0x0000u
#define WEBGL_GL_COLOR_BUFFER_BIT                   0x4000u
#define WEBGL_GL_SCISSOR_TEST                       0x0C11u
#define WEBGL_GL_TEXTURE_2D                         0x0DE1u
#define WEBGL_GL_UNSIGNED_BYTE                      0x1401u
#define WEBGL_GL_RGBA                               0x1908u
#define WEBGL_GL_NEAREST                            0x2600
#define WEBGL_GL_TEXTURE_MAG_FILTER                 0x2800u
#define WEBGL_GL_TEXTURE_MIN_FILTER                 0x2801u
#define WEBGL_GL_TEXTURE_WRAP_S                     0x2802u
#define WEBGL_GL_TEXTURE_WRAP_T                     0x2803u
#define WEBGL_GL_CLAMP_TO_EDGE                      0x812F
#define WEBGL_GL_COMPILE_STATUS                     0x8B81u
#define WEBGL_GL_LINK_STATUS                        0x8B82u
#define WEBGL_GL_INFO_LOG_LENGTH                    0x8B84u
#define WEBGL_GL_FRAGMENT_SHADER                    0x8B30u
#define WEBGL_GL_VERTEX_SHADER                      0x8B31u
#define WEBGL_GL_FRAMEBUFFER                        0x8D40u
#define WEBGL_GL_RENDERBUFFER                       0x8D41u
#define WEBGL_GL_READ_FRAMEBUFFER                   0x8CA8u
#define WEBGL_GL_DRAW_FRAMEBUFFER                   0x8CA9u
#define WEBGL_GL_COLOR_ATTACHMENT0                  0x8CE0u
#define WEBGL_GL_DEPTH_ATTACHMENT                   0x8D00u
#define WEBGL_GL_DEPTH_COMPONENT16                  0x81A5u
#define WEBGL_GL_FRAMEBUFFER_COMPLETE               0x8CD5u
#define WEBGL_GL_FRAMEBUFFER_INCOMPLETE_MISSING     0x8CD7u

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

// ============================================================================
// Dynamic EGL + GLES function tables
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
} WebGlEglApi;

typedef struct {
    WebGlEnum (WEBGL_APIENTRY *glGetError)(void);
    void      (WEBGL_APIENTRY *glViewport)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void      (WEBGL_APIENTRY *glScissor)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h);
    void      (WEBGL_APIENTRY *glClearColor)(WebGlFloat r, WebGlFloat g, WebGlFloat b, WebGlFloat a);
    void      (WEBGL_APIENTRY *glClearDepthf)(WebGlFloat d);
    void      (WEBGL_APIENTRY *glClearStencil)(WebGlInt s);
    void      (WEBGL_APIENTRY *glClear)(WebGlBitfield mask);
    void      (WEBGL_APIENTRY *glEnable)(WebGlEnum cap);
    void      (WEBGL_APIENTRY *glDisable)(WebGlEnum cap);
    void      (WEBGL_APIENTRY *glBlendFunc)(WebGlEnum sfactor, WebGlEnum dfactor);
    void      (WEBGL_APIENTRY *glDepthFunc)(WebGlEnum func);
    void      (WEBGL_APIENTRY *glCullFace)(WebGlEnum mode);
    void      (WEBGL_APIENTRY *glFrontFace)(WebGlEnum mode);

    void      (WEBGL_APIENTRY *glGenBuffers)(WebGlSizei n, WebGlUint *buffers);
    void      (WEBGL_APIENTRY *glDeleteBuffers)(WebGlSizei n, const WebGlUint *buffers);
    void      (WEBGL_APIENTRY *glBindBuffer)(WebGlEnum target, WebGlUint buffer);
    void      (WEBGL_APIENTRY *glBufferData)(WebGlEnum target, WebGlSizeiptr size, const void *data, WebGlEnum usage);
    void      (WEBGL_APIENTRY *glBufferSubData)(WebGlEnum target, WebGlIntptr offset, WebGlSizeiptr size, const void *data);

    WebGlUint (WEBGL_APIENTRY *glCreateShader)(WebGlEnum type);
    void      (WEBGL_APIENTRY *glDeleteShader)(WebGlUint shader);
    void      (WEBGL_APIENTRY *glShaderSource)(WebGlUint shader, WebGlSizei count, const char *const *string, const WebGlInt *length);
    void      (WEBGL_APIENTRY *glCompileShader)(WebGlUint shader);
    void      (WEBGL_APIENTRY *glGetShaderiv)(WebGlUint shader, WebGlEnum pname, WebGlInt *params);
    void      (WEBGL_APIENTRY *glGetShaderInfoLog)(WebGlUint shader, WebGlSizei bufsize, WebGlSizei *length, char *infolog);

    WebGlUint (WEBGL_APIENTRY *glCreateProgram)(void);
    void      (WEBGL_APIENTRY *glDeleteProgram)(WebGlUint program);
    void      (WEBGL_APIENTRY *glAttachShader)(WebGlUint program, WebGlUint shader);
    void      (WEBGL_APIENTRY *glLinkProgram)(WebGlUint program);
    void      (WEBGL_APIENTRY *glUseProgram)(WebGlUint program);
    void      (WEBGL_APIENTRY *glGetProgramiv)(WebGlUint program, WebGlEnum pname, WebGlInt *params);
    void      (WEBGL_APIENTRY *glGetProgramInfoLog)(WebGlUint program, WebGlSizei bufsize, WebGlSizei *length, char *infolog);
    WebGlInt  (WEBGL_APIENTRY *glGetAttribLocation)(WebGlUint program, const char *name);
    WebGlInt  (WEBGL_APIENTRY *glGetUniformLocation)(WebGlUint program, const char *name);

    void      (WEBGL_APIENTRY *glUniform1i)(WebGlInt loc, WebGlInt v0);
    void      (WEBGL_APIENTRY *glUniform1f)(WebGlInt loc, WebGlFloat v0);
    void      (WEBGL_APIENTRY *glUniform2f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1);
    void      (WEBGL_APIENTRY *glUniform3f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1, WebGlFloat v2);
    void      (WEBGL_APIENTRY *glUniform4f)(WebGlInt loc, WebGlFloat v0, WebGlFloat v1, WebGlFloat v2, WebGlFloat v3);
    void      (WEBGL_APIENTRY *glUniformMatrix4fv)(WebGlInt loc, WebGlSizei count, WebGlBoolean transpose, const WebGlFloat *value);

    void      (WEBGL_APIENTRY *glGenTextures)(WebGlSizei n, WebGlUint *textures);
    void      (WEBGL_APIENTRY *glDeleteTextures)(WebGlSizei n, const WebGlUint *textures);
    void      (WEBGL_APIENTRY *glActiveTexture)(WebGlEnum texture);
    void      (WEBGL_APIENTRY *glBindTexture)(WebGlEnum target, WebGlUint texture);
    void      (WEBGL_APIENTRY *glTexImage2D)(WebGlEnum target, WebGlInt level, WebGlInt internalformat, WebGlSizei w, WebGlSizei h, WebGlInt border, WebGlEnum format, WebGlEnum type, const void *pixels);
    void      (WEBGL_APIENTRY *glTexSubImage2D)(WebGlEnum target, WebGlInt level, WebGlInt xoff, WebGlInt yoff, WebGlSizei w, WebGlSizei h, WebGlEnum format, WebGlEnum type, const void *pixels);
    void      (WEBGL_APIENTRY *glTexParameteri)(WebGlEnum target, WebGlEnum pname, WebGlInt param);
    void      (WEBGL_APIENTRY *glGenerateMipmap)(WebGlEnum target);

    void      (WEBGL_APIENTRY *glEnableVertexAttribArray)(WebGlUint index);
    void      (WEBGL_APIENTRY *glDisableVertexAttribArray)(WebGlUint index);
    void      (WEBGL_APIENTRY *glVertexAttribPointer)(WebGlUint index, WebGlInt size, WebGlEnum type, WebGlBoolean normalized, WebGlSizei stride, const void *pointer);

    void      (WEBGL_APIENTRY *glGenFramebuffers)(WebGlSizei n, WebGlUint *fbos);
    void      (WEBGL_APIENTRY *glDeleteFramebuffers)(WebGlSizei n, const WebGlUint *fbos);
    void      (WEBGL_APIENTRY *glBindFramebuffer)(WebGlEnum target, WebGlUint fbo);
    void      (WEBGL_APIENTRY *glFramebufferTexture2D)(WebGlEnum target, WebGlEnum attachment, WebGlEnum textarget, WebGlUint tex, WebGlInt level);
    void      (WEBGL_APIENTRY *glFramebufferRenderbuffer)(WebGlEnum target, WebGlEnum attachment, WebGlEnum rbotarget, WebGlUint rbo);
    WebGlEnum (WEBGL_APIENTRY *glCheckFramebufferStatus)(WebGlEnum target);

    void      (WEBGL_APIENTRY *glGenRenderbuffers)(WebGlSizei n, WebGlUint *rbos);
    void      (WEBGL_APIENTRY *glDeleteRenderbuffers)(WebGlSizei n, const WebGlUint *rbos);
    void      (WEBGL_APIENTRY *glBindRenderbuffer)(WebGlEnum target, WebGlUint rbo);
    void      (WEBGL_APIENTRY *glRenderbufferStorage)(WebGlEnum target, WebGlEnum internalformat, WebGlSizei w, WebGlSizei h);

    void      (WEBGL_APIENTRY *glDrawArrays)(WebGlEnum mode, WebGlInt first, WebGlSizei count);
    void      (WEBGL_APIENTRY *glDrawElements)(WebGlEnum mode, WebGlSizei count, WebGlEnum type, const void *indices);
    void      (WEBGL_APIENTRY *glReadPixels)(WebGlInt x, WebGlInt y, WebGlSizei w, WebGlSizei h, WebGlEnum format, WebGlEnum type, void *pixels);
    void      (WEBGL_APIENTRY *glFinish)(void);

    // Optional GLES 3.0 entry points
    void      (WEBGL_APIENTRY *glGenVertexArrays)(WebGlSizei n, WebGlUint *arrays);
    void      (WEBGL_APIENTRY *glDeleteVertexArrays)(WebGlSizei n, const WebGlUint *arrays);
    void      (WEBGL_APIENTRY *glBindVertexArray)(WebGlUint array);
    void      (WEBGL_APIENTRY *glDrawArraysInstanced)(WebGlEnum mode, WebGlInt first, WebGlSizei count, WebGlSizei instancecount);
    void      (WEBGL_APIENTRY *glDrawElementsInstanced)(WebGlEnum mode, WebGlSizei count, WebGlEnum type, const void *indices, WebGlSizei instancecount);
    void      (WEBGL_APIENTRY *glGenSamplers)(WebGlSizei n, WebGlUint *samplers);
    void      (WEBGL_APIENTRY *glDeleteSamplers)(WebGlSizei n, const WebGlUint *samplers);
    void      (WEBGL_APIENTRY *glBindSampler)(WebGlUint unit, WebGlUint sampler);
} WebGlGlesApi;

// ============================================================================
// Context pool & deterministic software backend state
// ============================================================================

#define WEBGL_MAX_CONTEXTS        16u
#define WEBGL_MAX_PATH_BYTES      4096u
#define WEBGL_MAX_NAME_BYTES      1024u
#define WEBGL_MAX_SW_SHADERS      64u
#define WEBGL_MAX_SW_PROGRAMS     32u
#define WEBGL_MAX_SW_FBOS         32u
#define WEBGL_MAX_SW_SRC_BYTES    (64u * 1024u)
#define WEBGL_MAX_FB_BYTES        (256u * 1024u * 1024u)

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  shader_type;
    char     *source;
    size_t    source_len;
    int       compiled;
    int       compile_ok;
    char      info_log[128];
} SwShader;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  vs_id;
    uint32_t  fs_id;
    int       linked;
    int       link_ok;
    char      info_log[128];
} SwProgram;

typedef struct {
    int       active;
    uint32_t  id;
    uint32_t  color_tex;
    uint32_t  depth_rbo;
} SwFbo;

typedef struct {
    int             active;
    uint32_t        generation;
    int32_t         backend_kind;
    uint32_t        width;
    uint32_t        height;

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

    // Deterministic software fallback state
    uint8_t        *sw_rgba;
    size_t          sw_rgba_bytes;
    float           clear_r;
    float           clear_g;
    float           clear_b;
    float           clear_a;
    int             scissor_enabled;
    int32_t         scissor_x;
    int32_t         scissor_y;
    int32_t         scissor_w;
    int32_t         scissor_h;
    uint32_t        next_sw_id;
    uint32_t        bound_draw_fbo;
    SwShader        sw_shaders[WEBGL_MAX_SW_SHADERS];
    SwProgram       sw_programs[WEBGL_MAX_SW_PROGRAMS];
    SwFbo           sw_fbos[WEBGL_MAX_SW_FBOS];
} BridgeCtx;

static BridgeCtx g_ctxs[WEBGL_MAX_CONTEXTS];
static uint32_t  g_ctx_gen[WEBGL_MAX_CONTEXTS];

// ============================================================================
// Strict slice bounds, string, path, and dynamic-library helpers
// ============================================================================

static int bytes_ro_valid(WebGlBytesRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

static int bytes_rw_valid(WebGlBytesRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

static int floats_ro_valid(WebGlFloatsRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

static int copy_cstr_bounded(WebGlBytesRo src, char *dst, size_t cap) {
    if (!bytes_ro_valid(src) || cap == 0) {
        return 0;
    }
    if ((size_t)src.len >= cap) {
        return 0;
    }
    size_t n = (size_t)src.len;
    if (n > 0) {
        if (memchr(src.data, 0, n) != NULL) {
            return 0;
        }
        memcpy(dst, src.data, n);
    }
    dst[n] = '\0';
    return 1;
}

static int join_path2(char *dst, size_t cap, const char *a, const char *b) {
    size_t la = strlen(a);
    size_t lb = strlen(b);
    int need_sep = (la > 0 && a[la - 1] != '/' && a[la - 1] != '\\') ? 1 : 0;
    if (la + (size_t)need_sep + lb + 1 > cap) {
        return 0;
    }
    if (la > 0) {
        memcpy(dst, a, la);
    }
    if (need_sep) {
#ifdef _WIN32
        dst[la] = '\\';
#else
        dst[la] = '/';
#endif
    }
    if (lb > 0) {
        memcpy(dst + la + (size_t)need_sep, b, lb);
    }
    dst[la + (size_t)need_sep + lb] = '\0';
    return 1;
}

static int get_exe_dir(char *dst, size_t cap) {
    if (cap < 2) {
        return 0;
    }
#ifdef _WIN32
    char buf[WEBGL_MAX_PATH_BYTES];
    DWORD n = GetModuleFileNameA(NULL, buf, (DWORD)sizeof(buf));
    if (n == 0 || n >= (DWORD)sizeof(buf)) {
        return 0;
    }
    while (n > 0 && buf[n - 1] != '\\' && buf[n - 1] != '/') {
        n--;
    }
    if (n == 0 || (size_t)n >= cap) {
        return 0;
    }
    memcpy(dst, buf, (size_t)n);
    dst[n] = '\0';
    return 1;
#elif defined(__APPLE__)
    uint32_t sz = (uint32_t)cap;
    if (_NSGetExecutablePath(dst, &sz) != 0) {
        return 0;
    }
    size_t n = strlen(dst);
    while (n > 0 && dst[n - 1] != '/') {
        n--;
    }
    if (n == 0) {
        return 0;
    }
    dst[n] = '\0';
    return 1;
#else
    ssize_t n = readlink("/proc/self/exe", dst, cap - 1);
    if (n <= 0 || (size_t)n >= (ssize_t)(cap - 1)) {
        return 0;
    }
    while (n > 0 && dst[n - 1] != '/') {
        n--;
    }
    if (n == 0) {
        return 0;
    }
    dst[n] = '\0';
    return 1;
#endif
}

static WebGlLibHandle open_lib_path(const char *path) {
    if (!path || path[0] == '\0') {
        return NULL;
    }
#ifdef _WIN32
    return LoadLibraryA(path);
#else
    return dlopen(path, RTLD_NOW | RTLD_LOCAL);
#endif
}

static void close_lib(WebGlLibHandle lib) {
    if (!lib) {
        return;
    }
#ifdef _WIN32
    FreeLibrary(lib);
#else
    dlclose(lib);
#endif
}

static void *load_lib_sym(WebGlLibHandle lib, const char *name) {
    if (!lib || !name) {
        return NULL;
    }
    void *sym = NULL;
#ifdef _WIN32
    FARPROC fp = GetProcAddress(lib, name);
    memcpy(&sym, &fp, sizeof(sym));
#else
    sym = dlsym(lib, name);
#endif
    return sym;
}

static WebGlLibHandle open_angle_lib(const char *lib_dir, const char *const *names, size_t count) {
    char candidate[WEBGL_MAX_PATH_BYTES];
    if (lib_dir && lib_dir[0] != '\0') {
        for (size_t i = 0; i < count; i++) {
            if (join_path2(candidate, sizeof(candidate), lib_dir, names[i])) {
                WebGlLibHandle h = open_lib_path(candidate);
                if (h) {
                    return h;
                }
            }
        }
    }
    char exe_dir[WEBGL_MAX_PATH_BYTES];
    if (get_exe_dir(exe_dir, sizeof(exe_dir))) {
        for (size_t i = 0; i < count; i++) {
            if (join_path2(candidate, sizeof(candidate), exe_dir, names[i])) {
                WebGlLibHandle h = open_lib_path(candidate);
                if (h) {
                    return h;
                }
            }
        }
    }
    for (size_t i = 0; i < count; i++) {
        WebGlLibHandle h = open_lib_path(names[i]);
        if (h) {
            return h;
        }
    }
    return NULL;
}

static int load_egl_symbols(WebGlLibHandle egl_lib, WebGlEglApi *api) {
    memset(api, 0, sizeof(*api));
#define LOAD_EGL(fn)                                                    \
    do {                                                                \
        void *sym_ = load_lib_sym(egl_lib, #fn);                        \
        if (!sym_) {                                                    \
            return 0;                                                   \
        }                                                               \
        memcpy(&api->fn, &sym_, sizeof(api->fn));                       \
    } while (0)

    LOAD_EGL(eglGetDisplay);
    LOAD_EGL(eglInitialize);
    LOAD_EGL(eglTerminate);
    LOAD_EGL(eglChooseConfig);
    LOAD_EGL(eglCreatePbufferSurface);
    LOAD_EGL(eglDestroySurface);
    LOAD_EGL(eglBindAPI);
    LOAD_EGL(eglCreateContext);
    LOAD_EGL(eglDestroyContext);
    LOAD_EGL(eglMakeCurrent);
    LOAD_EGL(eglGetProcAddress);
#undef LOAD_EGL
    return 1;
}

static void *resolve_gles_sym(const WebGlEglApi *egl, WebGlLibHandle gles_lib, const char *name) {
    void *sym = NULL;
    if (egl && egl->eglGetProcAddress) {
        sym = egl->eglGetProcAddress(name);
    }
    if (!sym && gles_lib) {
        sym = load_lib_sym(gles_lib, name);
    }
    return sym;
}

static int load_gles_symbols(const WebGlEglApi *egl, WebGlLibHandle gles_lib, WebGlGlesApi *gl) {
    memset(gl, 0, sizeof(*gl));
#define LOAD_GL_REQ(fn)                                                 \
    do {                                                                \
        void *sym_ = resolve_gles_sym(egl, gles_lib, #fn);              \
        if (!sym_) {                                                    \
            return 0;                                                   \
        }                                                               \
        memcpy(&gl->fn, &sym_, sizeof(gl->fn));                         \
    } while (0)

#define LOAD_GL_OPT(fn)                                                 \
    do {                                                                \
        void *sym_ = resolve_gles_sym(egl, gles_lib, #fn);              \
        if (sym_) {                                                     \
            memcpy(&gl->fn, &sym_, sizeof(gl->fn));                     \
        }                                                               \
    } while (0)

    LOAD_GL_REQ(glGetError);
    LOAD_GL_REQ(glViewport);
    LOAD_GL_REQ(glScissor);
    LOAD_GL_REQ(glClearColor);
    LOAD_GL_REQ(glClearDepthf);
    LOAD_GL_REQ(glClearStencil);
    LOAD_GL_REQ(glClear);
    LOAD_GL_REQ(glEnable);
    LOAD_GL_REQ(glDisable);
    LOAD_GL_REQ(glBlendFunc);
    LOAD_GL_REQ(glDepthFunc);
    LOAD_GL_REQ(glCullFace);
    LOAD_GL_REQ(glFrontFace);
    LOAD_GL_REQ(glGenBuffers);
    LOAD_GL_REQ(glDeleteBuffers);
    LOAD_GL_REQ(glBindBuffer);
    LOAD_GL_REQ(glBufferData);
    LOAD_GL_REQ(glBufferSubData);
    LOAD_GL_REQ(glCreateShader);
    LOAD_GL_REQ(glDeleteShader);
    LOAD_GL_REQ(glShaderSource);
    LOAD_GL_REQ(glCompileShader);
    LOAD_GL_REQ(glGetShaderiv);
    LOAD_GL_REQ(glGetShaderInfoLog);
    LOAD_GL_REQ(glCreateProgram);
    LOAD_GL_REQ(glDeleteProgram);
    LOAD_GL_REQ(glAttachShader);
    LOAD_GL_REQ(glLinkProgram);
    LOAD_GL_REQ(glUseProgram);
    LOAD_GL_REQ(glGetProgramiv);
    LOAD_GL_REQ(glGetProgramInfoLog);
    LOAD_GL_REQ(glGetAttribLocation);
    LOAD_GL_REQ(glGetUniformLocation);
    LOAD_GL_REQ(glUniform1i);
    LOAD_GL_REQ(glUniform1f);
    LOAD_GL_REQ(glUniform2f);
    LOAD_GL_REQ(glUniform3f);
    LOAD_GL_REQ(glUniform4f);
    LOAD_GL_REQ(glUniformMatrix4fv);
    LOAD_GL_REQ(glGenTextures);
    LOAD_GL_REQ(glDeleteTextures);
    LOAD_GL_REQ(glActiveTexture);
    LOAD_GL_REQ(glBindTexture);
    LOAD_GL_REQ(glTexImage2D);
    LOAD_GL_REQ(glTexSubImage2D);
    LOAD_GL_REQ(glTexParameteri);
    LOAD_GL_REQ(glGenerateMipmap);
    LOAD_GL_REQ(glEnableVertexAttribArray);
    LOAD_GL_REQ(glDisableVertexAttribArray);
    LOAD_GL_REQ(glVertexAttribPointer);
    LOAD_GL_REQ(glGenFramebuffers);
    LOAD_GL_REQ(glDeleteFramebuffers);
    LOAD_GL_REQ(glBindFramebuffer);
    LOAD_GL_REQ(glFramebufferTexture2D);
    LOAD_GL_REQ(glFramebufferRenderbuffer);
    LOAD_GL_REQ(glCheckFramebufferStatus);
    LOAD_GL_REQ(glGenRenderbuffers);
    LOAD_GL_REQ(glDeleteRenderbuffers);
    LOAD_GL_REQ(glBindRenderbuffer);
    LOAD_GL_REQ(glRenderbufferStorage);
    LOAD_GL_REQ(glDrawArrays);
    LOAD_GL_REQ(glDrawElements);
    LOAD_GL_REQ(glReadPixels);
    LOAD_GL_REQ(glFinish);

    LOAD_GL_OPT(glGenVertexArrays);
    LOAD_GL_OPT(glDeleteVertexArrays);
    LOAD_GL_OPT(glBindVertexArray);
    LOAD_GL_OPT(glDrawArraysInstanced);
    LOAD_GL_OPT(glDrawElementsInstanced);
    LOAD_GL_OPT(glGenSamplers);
    LOAD_GL_OPT(glDeleteSamplers);
    LOAD_GL_OPT(glBindSampler);
#undef LOAD_GL_REQ
#undef LOAD_GL_OPT
    return 1;
}

static int open_angle_pair(const char *lib_dir, WebGlLibHandle *out_egl, WebGlLibHandle *out_gles) {
#ifdef _WIN32
    static const char *const kEglNames[]  = {"libEGL.dll"};
    static const char *const kGlesNames[] = {"libGLESv2.dll"};
#elif defined(__APPLE__)
    static const char *const kEglNames[]  = {"libEGL.dylib"};
    static const char *const kGlesNames[] = {"libGLESv2.dylib"};
#else
    static const char *const kEglNames[]  = {"libEGL.so", "libEGL.so.1"};
    static const char *const kGlesNames[] = {"libGLESv2.so", "libGLESv2.so.2"};
#endif
    WebGlLibHandle egl = open_angle_lib(lib_dir, kEglNames, sizeof(kEglNames) / sizeof(kEglNames[0]));
    if (!egl) {
        return 0;
    }
    WebGlLibHandle gles = open_angle_lib(lib_dir, kGlesNames, sizeof(kGlesNames) / sizeof(kGlesNames[0]));
    if (!gles) {
        close_lib(egl);
        return 0;
    }
    *out_egl = egl;
    *out_gles = gles;
    return 1;
}

// ============================================================================
// Handle lookup & overflow-safe buffer sizing
// ============================================================================

static BridgeCtx *lookup_ctx(uint32_t handle) {
    if (handle == 0) {
        return NULL;
    }
    uint32_t slot = (handle & 0xFFu);
    uint32_t gen = handle >> 8;
    if (slot == 0 || slot > WEBGL_MAX_CONTEXTS || gen == 0) {
        return NULL;
    }
    BridgeCtx *c = &g_ctxs[slot - 1];
    if (!c->active || c->generation != gen) {
        return NULL;
    }
    return c;
}

static int is_angle_ctx(const BridgeCtx *c) {
    return c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3 || c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2;
}

static int calc_rgba_bytes(uint32_t w, uint32_t h, size_t *out_bytes) {
    if (w == 0 || h == 0) {
        return 0;
    }
    uint64_t pixels = (uint64_t)w * (uint64_t)h;
    if (pixels > (uint64_t)WEBGL_MAX_FB_BYTES / 4u) {
        return 0;
    }
    uint64_t bytes = pixels * 4u;
    if (bytes > (uint64_t)(SIZE_MAX)) {
        return 0;
    }
    *out_bytes = (size_t)bytes;
    return 1;
}

static uint8_t float_to_u8(float v) {
    if (v <= 0.0f || !(v == v)) {
        return 0u;
    }
    if (v >= 1.0f) {
        return 255u;
    }
    return (uint8_t)(v * 255.0f + 0.5f);
}

// ============================================================================
// ANGLE offscreen FBO lifecycle
// ============================================================================

static int angle_create_offscreen_fbo(BridgeCtx *c, uint32_t w, uint32_t h) {
    if (c->default_fbo != 0) {
        c->gl.glDeleteFramebuffers(1, &c->default_fbo);
        c->default_fbo = 0;
    }
    if (c->default_color_tex != 0) {
        c->gl.glDeleteTextures(1, &c->default_color_tex);
        c->default_color_tex = 0;
    }
    if (c->default_depth_rbo != 0) {
        c->gl.glDeleteRenderbuffers(1, &c->default_depth_rbo);
        c->default_depth_rbo = 0;
    }

    c->gl.glGenFramebuffers(1, &c->default_fbo);
    c->gl.glGenTextures(1, &c->default_color_tex);
    c->gl.glGenRenderbuffers(1, &c->default_depth_rbo);
    if (c->default_fbo == 0 || c->default_color_tex == 0 || c->default_depth_rbo == 0) {
        return 0;
    }

    c->gl.glBindTexture(WEBGL_GL_TEXTURE_2D, c->default_color_tex);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_MIN_FILTER, WEBGL_GL_NEAREST);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_MAG_FILTER, WEBGL_GL_NEAREST);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_WRAP_S, WEBGL_GL_CLAMP_TO_EDGE);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_WRAP_T, WEBGL_GL_CLAMP_TO_EDGE);
    c->gl.glTexImage2D(
        WEBGL_GL_TEXTURE_2D,
        0,
        (WebGlInt)WEBGL_GL_RGBA,
        (WebGlSizei)w,
        (WebGlSizei)h,
        0,
        WEBGL_GL_RGBA,
        WEBGL_GL_UNSIGNED_BYTE,
        NULL
    );

    c->gl.glBindRenderbuffer(WEBGL_GL_RENDERBUFFER, c->default_depth_rbo);
    c->gl.glRenderbufferStorage(
        WEBGL_GL_RENDERBUFFER,
        WEBGL_GL_DEPTH_COMPONENT16,
        (WebGlSizei)w,
        (WebGlSizei)h
    );

    c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, c->default_fbo);
    c->gl.glFramebufferTexture2D(
        WEBGL_GL_FRAMEBUFFER,
        WEBGL_GL_COLOR_ATTACHMENT0,
        WEBGL_GL_TEXTURE_2D,
        c->default_color_tex,
        0
    );
    c->gl.glFramebufferRenderbuffer(
        WEBGL_GL_FRAMEBUFFER,
        WEBGL_GL_DEPTH_ATTACHMENT,
        WEBGL_GL_RENDERBUFFER,
        c->default_depth_rbo
    );

    WebGlEnum status = c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
    c->gl.glViewport(0, 0, (WebGlSizei)w, (WebGlSizei)h);
    return status == WEBGL_GL_FRAMEBUFFER_COMPLETE ? 1 : 0;
}

static void angle_teardown(BridgeCtx *c) {
    if (c->egl_dpy != WEBGL_EGL_NO_DISPLAY && c->egl.eglMakeCurrent) {
        if (c->egl_ctx != WEBGL_EGL_NO_CONTEXT && c->egl_surf != WEBGL_EGL_NO_SURFACE) {
            c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx);
            if (c->default_fbo && c->gl.glDeleteFramebuffers) {
                c->gl.glDeleteFramebuffers(1, &c->default_fbo);
            }
            if (c->default_color_tex && c->gl.glDeleteTextures) {
                c->gl.glDeleteTextures(1, &c->default_color_tex);
            }
            if (c->default_depth_rbo && c->gl.glDeleteRenderbuffers) {
                c->gl.glDeleteRenderbuffers(1, &c->default_depth_rbo);
            }
        }
        c->egl.eglMakeCurrent(c->egl_dpy, WEBGL_EGL_NO_SURFACE, WEBGL_EGL_NO_SURFACE, WEBGL_EGL_NO_CONTEXT);
    }
    if (c->egl_ctx != WEBGL_EGL_NO_CONTEXT && c->egl.eglDestroyContext) {
        c->egl.eglDestroyContext(c->egl_dpy, c->egl_ctx);
    }
    if (c->egl_surf != WEBGL_EGL_NO_SURFACE && c->egl.eglDestroySurface) {
        c->egl.eglDestroySurface(c->egl_dpy, c->egl_surf);
    }
    if (c->egl_dpy != WEBGL_EGL_NO_DISPLAY && c->egl.eglTerminate) {
        c->egl.eglTerminate(c->egl_dpy);
    }
    close_lib(c->gles_lib);
    close_lib(c->egl_lib);
    c->egl_lib = NULL;
    c->gles_lib = NULL;
    c->egl_dpy = WEBGL_EGL_NO_DISPLAY;
    c->egl_surf = WEBGL_EGL_NO_SURFACE;
    c->egl_ctx = WEBGL_EGL_NO_CONTEXT;
    c->default_fbo = 0;
    c->default_color_tex = 0;
    c->default_depth_rbo = 0;
}

static int try_init_angle(BridgeCtx *c, uint32_t w, uint32_t h, const char *lib_dir) {
    if (!open_angle_pair(lib_dir, &c->egl_lib, &c->gles_lib)) {
        return 0;
    }
    if (!load_egl_symbols(c->egl_lib, &c->egl)) {
        angle_teardown(c);
        return 0;
    }
    c->egl_dpy = c->egl.eglGetDisplay(WEBGL_EGL_DEFAULT_DISPLAY);
    if (c->egl_dpy == WEBGL_EGL_NO_DISPLAY) {
        angle_teardown(c);
        return 0;
    }
    WebGlEglInt major = 0;
    WebGlEglInt minor = 0;
    if (c->egl.eglInitialize(c->egl_dpy, &major, &minor) != WEBGL_EGL_TRUE) {
        c->egl_dpy = WEBGL_EGL_NO_DISPLAY;
        angle_teardown(c);
        return 0;
    }
    if (c->egl.eglBindAPI(WEBGL_EGL_OPENGL_ES_API) != WEBGL_EGL_TRUE) {
        angle_teardown(c);
        return 0;
    }

    const WebGlEglInt cfg_es3[] = {
        WEBGL_EGL_SURFACE_TYPE,    WEBGL_EGL_PBUFFER_BIT,
        WEBGL_EGL_RENDERABLE_TYPE, WEBGL_EGL_OPENGL_ES3_BIT,
        WEBGL_EGL_RED_SIZE,        8,
        WEBGL_EGL_GREEN_SIZE,      8,
        WEBGL_EGL_BLUE_SIZE,       8,
        WEBGL_EGL_ALPHA_SIZE,      8,
        WEBGL_EGL_DEPTH_SIZE,      16,
        WEBGL_EGL_NONE
    };
    const WebGlEglInt cfg_es2[] = {
        WEBGL_EGL_SURFACE_TYPE,    WEBGL_EGL_PBUFFER_BIT,
        WEBGL_EGL_RENDERABLE_TYPE, WEBGL_EGL_OPENGL_ES2_BIT,
        WEBGL_EGL_RED_SIZE,        8,
        WEBGL_EGL_GREEN_SIZE,      8,
        WEBGL_EGL_BLUE_SIZE,       8,
        WEBGL_EGL_ALPHA_SIZE,      8,
        WEBGL_EGL_DEPTH_SIZE,      16,
        WEBGL_EGL_NONE
    };

    WebGlEglConfig cfg = NULL;
    WebGlEglInt num_cfg = 0;
    int es3 = 0;
    if (c->egl.eglChooseConfig(c->egl_dpy, cfg_es3, &cfg, 1, &num_cfg) == WEBGL_EGL_TRUE && num_cfg > 0) {
        es3 = 1;
    } else if (c->egl.eglChooseConfig(c->egl_dpy, cfg_es2, &cfg, 1, &num_cfg) != WEBGL_EGL_TRUE || num_cfg == 0) {
        angle_teardown(c);
        return 0;
    }

    const WebGlEglInt pbuf_attribs[] = {
        WEBGL_EGL_WIDTH,  1,
        WEBGL_EGL_HEIGHT, 1,
        WEBGL_EGL_NONE
    };
    c->egl_surf = c->egl.eglCreatePbufferSurface(c->egl_dpy, cfg, pbuf_attribs);
    if (c->egl_surf == WEBGL_EGL_NO_SURFACE) {
        angle_teardown(c);
        return 0;
    }

    if (es3) {
        const WebGlEglInt ctx3[] = {WEBGL_EGL_CONTEXT_CLIENT_VERSION, 3, WEBGL_EGL_NONE};
        c->egl_ctx = c->egl.eglCreateContext(c->egl_dpy, cfg, WEBGL_EGL_NO_CONTEXT, ctx3);
    }
    if (c->egl_ctx == WEBGL_EGL_NO_CONTEXT) {
        es3 = 0;
        const WebGlEglInt ctx2[] = {WEBGL_EGL_CONTEXT_CLIENT_VERSION, 2, WEBGL_EGL_NONE};
        c->egl_ctx = c->egl.eglCreateContext(c->egl_dpy, cfg, WEBGL_EGL_NO_CONTEXT, ctx2);
    }
    if (c->egl_ctx == WEBGL_EGL_NO_CONTEXT) {
        angle_teardown(c);
        return 0;
    }
    if (c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) != WEBGL_EGL_TRUE) {
        angle_teardown(c);
        return 0;
    }
    if (!load_gles_symbols(&c->egl, c->gles_lib, &c->gl)) {
        angle_teardown(c);
        return 0;
    }
    if (!angle_create_offscreen_fbo(c, w, h)) {
        angle_teardown(c);
        return 0;
    }
    c->backend_kind = es3 ? WEBGL_ACTIVE_ANGLE_GLES3 : WEBGL_ACTIVE_ANGLE_GLES2;
    return 1;
}

// ============================================================================
// Software fallback helpers
// ============================================================================

static void sw_teardown(BridgeCtx *c) {
    free(c->sw_rgba);
    c->sw_rgba = NULL;
    c->sw_rgba_bytes = 0;
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
        free(c->sw_shaders[i].source);
        c->sw_shaders[i].source = NULL;
        c->sw_shaders[i].active = 0;
    }
    memset(c->sw_programs, 0, sizeof(c->sw_programs));
    memset(c->sw_fbos, 0, sizeof(c->sw_fbos));
}

static SwShader *sw_find_shader(BridgeCtx *c, uint32_t id) {
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
        if (c->sw_shaders[i].active && c->sw_shaders[i].id == id) {
            return &c->sw_shaders[i];
        }
    }
    return NULL;
}

static SwProgram *sw_find_program(BridgeCtx *c, uint32_t id) {
    for (uint32_t i = 0; i < WEBGL_MAX_SW_PROGRAMS; i++) {
        if (c->sw_programs[i].active && c->sw_programs[i].id == id) {
            return &c->sw_programs[i];
        }
    }
    return NULL;
}

static SwFbo *sw_find_fbo(BridgeCtx *c, uint32_t id) {
    for (uint32_t i = 0; i < WEBGL_MAX_SW_FBOS; i++) {
        if (c->sw_fbos[i].active && c->sw_fbos[i].id == id) {
            return &c->sw_fbos[i];
        }
    }
    return NULL;
}

static int is_ident_char(char ch) {
    return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
           (ch >= '0' && ch <= '9') || ch == '_';
}

static int source_contains_ident(const char *src, size_t src_len, const char *name, size_t name_len) {
    if (!src || name_len == 0 || name_len > src_len) {
        return 0;
    }
    size_t limit = src_len - name_len;
    for (size_t i = 0; i <= limit; i++) {
        if (memcmp(src + i, name, name_len) == 0) {
            int left_ok = (i == 0) || !is_ident_char(src[i - 1]);
            int right_ok = (i + name_len == src_len) || !is_ident_char(src[i + name_len]);
            if (left_ok && right_ok) {
                return 1;
            }
        }
    }
    return 0;
}

static int32_t sw_hash_location(const char *name, size_t len) {
    uint32_t h = 2166136261u;
    for (size_t i = 0; i < len; i++) {
        h ^= (uint8_t)name[i];
        h *= 16777619u;
    }
    return (int32_t)(h & 0x7FFFu);
}

static int copy_log_to_slice(const char *msg, WebGlBytesRw dst) {
    if (!bytes_rw_valid(dst)) {
        return 0;
    }
    size_t n = strlen(msg);
    if ((int64_t)n > dst.len) {
        n = (size_t)dst.len;
    }
    if (n > 0) {
        memcpy(dst.data, msg, n);
    }
    return (int32_t)n;
}

// ============================================================================
// Exported C11 bridge API
// ============================================================================

int32_t webgl_bridge_probe_angle(WebGlBytesRo lib_dir) {
    char dir_buf[WEBGL_MAX_PATH_BYTES];
    dir_buf[0] = '\0';
    if (lib_dir.len > 0 && !copy_cstr_bounded(lib_dir, dir_buf, sizeof(dir_buf))) {
        return 0;
    }
    WebGlLibHandle egl_lib = NULL;
    WebGlLibHandle gles_lib = NULL;
    if (!open_angle_pair(dir_buf, &egl_lib, &gles_lib)) {
        return 0;
    }
    WebGlEglApi egl;
    int ok = load_egl_symbols(egl_lib, &egl);
    close_lib(gles_lib);
    close_lib(egl_lib);
    return ok ? 1 : 0;
}

uint32_t webgl_bridge_create_context(
    uint32_t     width,
    uint32_t     height,
    int32_t      requested_backend,
    WebGlBytesRo lib_dir,
    int32_t     *out_active_backend
) {
    if (out_active_backend) {
        *out_active_backend = WEBGL_ACTIVE_NONE;
    }
    size_t fb_bytes = 0;
    if (!calc_rgba_bytes(width, height, &fb_bytes)) {
        return 0;
    }
    char dir_buf[WEBGL_MAX_PATH_BYTES];
    dir_buf[0] = '\0';
    if (lib_dir.len > 0 && !copy_cstr_bounded(lib_dir, dir_buf, sizeof(dir_buf))) {
        return 0;
    }

    uint32_t slot_idx = WEBGL_MAX_CONTEXTS;
    for (uint32_t i = 0; i < WEBGL_MAX_CONTEXTS; i++) {
        if (!g_ctxs[i].active) {
            slot_idx = i;
            break;
        }
    }
    if (slot_idx >= WEBGL_MAX_CONTEXTS) {
        return 0;
    }

    BridgeCtx *c = &g_ctxs[slot_idx];
    memset(c, 0, sizeof(*c));
    c->width = width;
    c->height = height;
    c->scissor_w = (int32_t)width;
    c->scissor_h = (int32_t)height;
    c->next_sw_id = 1u;

    int angle_ok = 0;
    if (requested_backend == WEBGL_REQ_AUTO_ANGLE) {
        angle_ok = try_init_angle(c, width, height, dir_buf);
    }

    if (!angle_ok) {
        c->sw_rgba = (uint8_t *)calloc(1, fb_bytes);
        if (!c->sw_rgba) {
            memset(c, 0, sizeof(*c));
            return 0;
        }
        c->sw_rgba_bytes = fb_bytes;
        c->backend_kind = WEBGL_ACTIVE_SOFTWARE_NULL;
    }

    g_ctx_gen[slot_idx] = (g_ctx_gen[slot_idx] + 1u) & 0x00FFFFFFu;
    if (g_ctx_gen[slot_idx] == 0) {
        g_ctx_gen[slot_idx] = 1u;
    }
    c->generation = g_ctx_gen[slot_idx];
    c->active = 1;

    if (out_active_backend) {
        *out_active_backend = c->backend_kind;
    }
    return (c->generation << 8) | (slot_idx + 1u);
}

void webgl_bridge_destroy_context(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (is_angle_ctx(c)) {
        angle_teardown(c);
    }
    sw_teardown(c);
    memset(c, 0, sizeof(*c));
}

int32_t webgl_bridge_resize(uint32_t handle, uint32_t width, uint32_t height) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    size_t fb_bytes = 0;
    if (!calc_rgba_bytes(width, height, &fb_bytes)) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        if (c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) != WEBGL_EGL_TRUE) {
            return 0;
        }
        if (!angle_create_offscreen_fbo(c, width, height)) {
            return 0;
        }
    } else {
        uint8_t *buf = (uint8_t *)calloc(1, fb_bytes);
        if (!buf) {
            return 0;
        }
        free(c->sw_rgba);
        c->sw_rgba = buf;
        c->sw_rgba_bytes = fb_bytes;
    }
    c->width = width;
    c->height = height;
    return 1;
}

int32_t webgl_bridge_make_current(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (!is_angle_ctx(c)) {
        return 1;
    }
    return c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) == WEBGL_EGL_TRUE ? 1 : 0;
}

uint32_t webgl_bridge_get_error(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return WEBGL_GL_NO_ERROR;
    }
    return c->gl.glGetError();
}

// ---- Buffers ---------------------------------------------------------------

uint32_t webgl_bridge_create_buffer(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenBuffers(1, &id);
        return id;
    }
    return c->next_sw_id++;
}

void webgl_bridge_delete_buffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !is_angle_ctx(c)) {
        return;
    }
    WebGlUint bid = id;
    c->gl.glDeleteBuffers(1, &bid);
}

void webgl_bridge_bind_buffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glBindBuffer(target, id);
}

void webgl_bridge_buffer_data(
    uint32_t     handle,
    uint32_t     target,
    uint64_t     byte_len,
    WebGlBytesRo data,
    uint32_t     usage
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !bytes_ro_valid(data) || !is_angle_ctx(c)) {
        return;
    }
    if (byte_len > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    const void *ptr = NULL;
    if (data.len > 0) {
        if ((uint64_t)data.len < byte_len) {
            return;
        }
        ptr = data.data;
    }
    c->gl.glBufferData(target, (WebGlSizeiptr)byte_len, ptr, usage);
}

void webgl_bridge_buffer_sub_data(uint32_t handle, uint32_t target, uint64_t offset, WebGlBytesRo data) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !bytes_ro_valid(data) || !is_angle_ctx(c)) {
        return;
    }
    if (offset > (uint64_t)PTRDIFF_MAX || (uint64_t)data.len > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    if (data.len == 0) {
        return;
    }
    c->gl.glBufferSubData(target, (WebGlIntptr)offset, (WebGlSizeiptr)data.len, data.data);
}

// ---- Shaders & Programs ----------------------------------------------------

uint32_t webgl_bridge_create_shader(uint32_t handle, uint32_t shader_type) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        return c->gl.glCreateShader(shader_type);
    }
    uint32_t id = c->next_sw_id++;
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
        if (!c->sw_shaders[i].active) {
            memset(&c->sw_shaders[i], 0, sizeof(c->sw_shaders[i]));
            c->sw_shaders[i].active = 1;
            c->sw_shaders[i].id = id;
            c->sw_shaders[i].shader_type = shader_type;
            break;
        }
    }
    return id;
}

void webgl_bridge_delete_shader(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glDeleteShader(id);
        return;
    }
    SwShader *sh = sw_find_shader(c, id);
    if (sh) {
        free(sh->source);
        memset(sh, 0, sizeof(*sh));
    }
}

void webgl_bridge_shader_source(uint32_t handle, uint32_t id, WebGlBytesRo src) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !bytes_ro_valid(src)) {
        return;
    }
    if (is_angle_ctx(c)) {
        const char *ptr = src.len > 0 ? (const char *)src.data : "";
        WebGlInt len = (WebGlInt)src.len;
        c->gl.glShaderSource(id, 1, &ptr, &len);
        return;
    }
    SwShader *sh = sw_find_shader(c, id);
    if (!sh) {
        return;
    }
    size_t n = (size_t)src.len;
    if (n > WEBGL_MAX_SW_SRC_BYTES) {
        n = WEBGL_MAX_SW_SRC_BYTES;
    }
    char *copy = (char *)malloc(n + 1);
    if (!copy) {
        return;
    }
    if (n > 0) {
        memcpy(copy, src.data, n);
    }
    copy[n] = '\0';
    free(sh->source);
    sh->source = copy;
    sh->source_len = n;
    sh->compiled = 0;
    sh->compile_ok = 0;
    sh->info_log[0] = '\0';
}

int32_t webgl_bridge_compile_shader(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        c->gl.glCompileShader(id);
        WebGlInt ok = 0;
        c->gl.glGetShaderiv(id, WEBGL_GL_COMPILE_STATUS, &ok);
        return ok != 0 ? 1 : 0;
    }
    SwShader *sh = sw_find_shader(c, id);
    if (!sh) {
        return 0;
    }
    sh->compiled = 1;
    if (!sh->source || sh->source_len == 0) {
        sh->compile_ok = 0;
        strcpy(sh->info_log, "empty shader source");
        return 0;
    }
    if (strstr(sh->source, "main") == NULL) {
        sh->compile_ok = 0;
        strcpy(sh->info_log, "shader missing main entry point");
        return 0;
    }
    sh->compile_ok = 1;
    sh->info_log[0] = '\0';
    return 1;
}

int32_t webgl_bridge_get_shader_info_log(uint32_t handle, uint32_t id, WebGlBytesRw dst) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !bytes_rw_valid(dst)) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        if (dst.len == 0) {
            return 0;
        }
        WebGlSizei out_len = 0;
        c->gl.glGetShaderInfoLog(id, (WebGlSizei)dst.len, &out_len, (char *)dst.data);
        return out_len > 0 ? out_len : 0;
    }
    SwShader *sh = sw_find_shader(c, id);
    if (!sh) {
        return 0;
    }
    return copy_log_to_slice(sh->info_log, dst);
}

uint32_t webgl_bridge_create_program(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        return c->gl.glCreateProgram();
    }
    uint32_t id = c->next_sw_id++;
    for (uint32_t i = 0; i < WEBGL_MAX_SW_PROGRAMS; i++) {
        if (!c->sw_programs[i].active) {
            memset(&c->sw_programs[i], 0, sizeof(c->sw_programs[i]));
            c->sw_programs[i].active = 1;
            c->sw_programs[i].id = id;
            break;
        }
    }
    return id;
}

void webgl_bridge_delete_program(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glDeleteProgram(id);
        return;
    }
    SwProgram *pr = sw_find_program(c, id);
    if (pr) {
        memset(pr, 0, sizeof(*pr));
    }
}

void webgl_bridge_attach_shader(uint32_t handle, uint32_t prog_id, uint32_t shader_id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || prog_id == 0 || shader_id == 0) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glAttachShader(prog_id, shader_id);
        return;
    }
    SwProgram *pr = sw_find_program(c, prog_id);
    SwShader *sh = sw_find_shader(c, shader_id);
    if (!pr || !sh) {
        return;
    }
    if (sh->shader_type == WEBGL_GL_VERTEX_SHADER) {
        pr->vs_id = shader_id;
    } else if (sh->shader_type == WEBGL_GL_FRAGMENT_SHADER) {
        pr->fs_id = shader_id;
    }
}

int32_t webgl_bridge_link_program(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        c->gl.glLinkProgram(prog_id);
        WebGlInt ok = 0;
        c->gl.glGetProgramiv(prog_id, WEBGL_GL_LINK_STATUS, &ok);
        return ok != 0 ? 1 : 0;
    }
    SwProgram *pr = sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    pr->linked = 1;
    SwShader *vs = sw_find_shader(c, pr->vs_id);
    SwShader *fs = sw_find_shader(c, pr->fs_id);
    if (!vs || !fs || !vs->compile_ok || !fs->compile_ok) {
        pr->link_ok = 0;
        strcpy(pr->info_log, "program requires compiled vertex and fragment shaders");
        return 0;
    }
    pr->link_ok = 1;
    pr->info_log[0] = '\0';
    return 1;
}

int32_t webgl_bridge_get_program_info_log(uint32_t handle, uint32_t prog_id, WebGlBytesRw dst) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || prog_id == 0 || !bytes_rw_valid(dst)) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        if (dst.len == 0) {
            return 0;
        }
        WebGlSizei out_len = 0;
        c->gl.glGetProgramInfoLog(prog_id, (WebGlSizei)dst.len, &out_len, (char *)dst.data);
        return out_len > 0 ? out_len : 0;
    }
    SwProgram *pr = sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    return copy_log_to_slice(pr->info_log, dst);
}

void webgl_bridge_use_program(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUseProgram(prog_id);
}

int32_t webgl_bridge_get_attrib_location(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 || !copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return -1;
    }
    if (is_angle_ctx(c)) {
        return c->gl.glGetAttribLocation(prog_id, name_buf);
    }
    SwProgram *pr = sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    SwShader *vs = sw_find_shader(c, pr->vs_id);
    if (!vs || !source_contains_ident(vs->source, vs->source_len, name_buf, (size_t)name.len)) {
        return -1;
    }
    return sw_hash_location(name_buf, (size_t)name.len) & 15;
}

int32_t webgl_bridge_get_uniform_location(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 || !copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return -1;
    }
    if (is_angle_ctx(c)) {
        return c->gl.glGetUniformLocation(prog_id, name_buf);
    }
    SwProgram *pr = sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    SwShader *vs = sw_find_shader(c, pr->vs_id);
    SwShader *fs = sw_find_shader(c, pr->fs_id);
    int found = 0;
    if (vs && source_contains_ident(vs->source, vs->source_len, name_buf, (size_t)name.len)) {
        found = 1;
    }
    if (!found && fs && source_contains_ident(fs->source, fs->source_len, name_buf, (size_t)name.len)) {
        found = 1;
    }
    return found ? sw_hash_location(name_buf, (size_t)name.len) : -1;
}

void webgl_bridge_uniform1i(uint32_t handle, int32_t loc, int32_t v0) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform1i(loc, v0);
}

void webgl_bridge_uniform1f(uint32_t handle, int32_t loc, float v0) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform1f(loc, v0);
}

void webgl_bridge_uniform2f(uint32_t handle, int32_t loc, float v0, float v1) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform2f(loc, v0, v1);
}

void webgl_bridge_uniform3f(uint32_t handle, int32_t loc, float v0, float v1, float v2) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform3f(loc, v0, v1, v2);
}

void webgl_bridge_uniform4f(uint32_t handle, int32_t loc, float v0, float v1, float v2, float v3) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform4f(loc, v0, v1, v2, v3);
}

void webgl_bridge_uniform_matrix4fv(uint32_t handle, int32_t loc, int32_t transpose, WebGlFloatsRo value) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || loc < 0 || !floats_ro_valid(value) || value.len < 16 || (value.len % 16) != 0) {
        return;
    }
    if (!is_angle_ctx(c)) {
        return;
    }
    WebGlSizei mat_count = (WebGlSizei)(value.len / 16);
    c->gl.glUniformMatrix4fv(loc, mat_count, transpose ? 1u : 0u, value.data);
}

// ---- Textures & Samplers ---------------------------------------------------

uint32_t webgl_bridge_create_texture(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenTextures(1, &id);
        return id;
    }
    return c->next_sw_id++;
}

void webgl_bridge_delete_texture(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !is_angle_ctx(c)) {
        return;
    }
    WebGlUint tid = id;
    c->gl.glDeleteTextures(1, &tid);
}

void webgl_bridge_active_texture(uint32_t handle, uint32_t unit_enum) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glActiveTexture(unit_enum);
}

void webgl_bridge_bind_texture(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glBindTexture(target, id);
}

void webgl_bridge_tex_image_2d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    uint32_t     internal_format,
    int32_t      width,
    int32_t      height,
    int32_t      border,
    uint32_t     format,
    uint32_t     pixel_type,
    WebGlBytesRo pixels
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !bytes_ro_valid(pixels) || !is_angle_ctx(c)) {
        return;
    }
    const void *ptr = pixels.len > 0 ? (const void *)pixels.data : NULL;
    c->gl.glTexImage2D(target, level, (WebGlInt)internal_format, width, height, border, format, pixel_type, ptr);
}

void webgl_bridge_tex_sub_image_2d(
    uint32_t     handle,
    uint32_t     target,
    int32_t      level,
    int32_t      xoffset,
    int32_t      yoffset,
    int32_t      width,
    int32_t      height,
    uint32_t     format,
    uint32_t     pixel_type,
    WebGlBytesRo pixels
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !bytes_ro_valid(pixels) || pixels.len == 0 || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glTexSubImage2D(target, level, xoffset, yoffset, width, height, format, pixel_type, pixels.data);
}

void webgl_bridge_tex_parameteri(uint32_t handle, uint32_t target, uint32_t pname, int32_t param) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glTexParameteri(target, pname, param);
}

void webgl_bridge_generate_mipmap(uint32_t handle, uint32_t target) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glGenerateMipmap(target);
}

uint32_t webgl_bridge_create_sampler(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c) && c->gl.glGenSamplers) {
        WebGlUint id = 0;
        c->gl.glGenSamplers(1, &id);
        return id;
    }
    return c->next_sw_id++;
}

void webgl_bridge_delete_sampler(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !is_angle_ctx(c) || !c->gl.glDeleteSamplers) {
        return;
    }
    WebGlUint sid = id;
    c->gl.glDeleteSamplers(1, &sid);
}

void webgl_bridge_bind_sampler(uint32_t handle, uint32_t unit, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c) || !c->gl.glBindSampler) {
        return;
    }
    c->gl.glBindSampler(unit, id);
}

// ---- VAOs & Vertex Attributes ----------------------------------------------

uint32_t webgl_bridge_create_vertex_array(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c) && c->gl.glGenVertexArrays) {
        WebGlUint id = 0;
        c->gl.glGenVertexArrays(1, &id);
        return id;
    }
    return c->next_sw_id++;
}

void webgl_bridge_delete_vertex_array(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !is_angle_ctx(c) || !c->gl.glDeleteVertexArrays) {
        return;
    }
    WebGlUint vid = id;
    c->gl.glDeleteVertexArrays(1, &vid);
}

void webgl_bridge_bind_vertex_array(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c) || !c->gl.glBindVertexArray) {
        return;
    }
    c->gl.glBindVertexArray(id);
}

void webgl_bridge_enable_vertex_attrib_array(uint32_t handle, uint32_t index) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glEnableVertexAttribArray(index);
}

void webgl_bridge_disable_vertex_attrib_array(uint32_t handle, uint32_t index) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glDisableVertexAttribArray(index);
}

void webgl_bridge_vertex_attrib_pointer(
    uint32_t handle,
    uint32_t index,
    int32_t  size,
    uint32_t data_type,
    int32_t  normalized,
    int32_t  stride,
    uint64_t offset
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glVertexAttribPointer(index, size, data_type, normalized ? 1u : 0u, stride, ptr);
}

// ---- Framebuffers & Renderbuffers ------------------------------------------

uint32_t webgl_bridge_create_framebuffer(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenFramebuffers(1, &id);
        return id;
    }
    uint32_t id = c->next_sw_id++;
    for (uint32_t i = 0; i < WEBGL_MAX_SW_FBOS; i++) {
        if (!c->sw_fbos[i].active) {
            memset(&c->sw_fbos[i], 0, sizeof(c->sw_fbos[i]));
            c->sw_fbos[i].active = 1;
            c->sw_fbos[i].id = id;
            break;
        }
    }
    return id;
}

void webgl_bridge_delete_framebuffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (is_angle_ctx(c)) {
        WebGlUint fid = id;
        c->gl.glDeleteFramebuffers(1, &fid);
        return;
    }
    SwFbo *fb = sw_find_fbo(c, id);
    if (fb) {
        memset(fb, 0, sizeof(*fb));
    }
}

void webgl_bridge_bind_framebuffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (is_angle_ctx(c)) {
        WebGlUint real_id = (id == 0) ? c->default_fbo : id;
        c->gl.glBindFramebuffer(target, real_id);
        return;
    }
    if (target == WEBGL_GL_FRAMEBUFFER || target == WEBGL_GL_DRAW_FRAMEBUFFER) {
        c->bound_draw_fbo = id;
    }
}

void webgl_bridge_framebuffer_texture_2d(
    uint32_t handle,
    uint32_t target,
    uint32_t attachment,
    uint32_t tex_target,
    uint32_t tex_id,
    int32_t  level
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glFramebufferTexture2D(target, attachment, tex_target, tex_id, level);
        return;
    }
    SwFbo *fb = sw_find_fbo(c, c->bound_draw_fbo);
    if (fb && attachment == WEBGL_GL_COLOR_ATTACHMENT0) {
        fb->color_tex = tex_id;
    }
}

void webgl_bridge_framebuffer_renderbuffer(
    uint32_t handle,
    uint32_t target,
    uint32_t attachment,
    uint32_t rbo_target,
    uint32_t rbo_id
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glFramebufferRenderbuffer(target, attachment, rbo_target, rbo_id);
        return;
    }
    SwFbo *fb = sw_find_fbo(c, c->bound_draw_fbo);
    if (fb && attachment == WEBGL_GL_DEPTH_ATTACHMENT) {
        fb->depth_rbo = rbo_id;
    }
}

uint32_t webgl_bridge_check_framebuffer_status(uint32_t handle, uint32_t target) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        return c->gl.glCheckFramebufferStatus(target);
    }
    if (c->bound_draw_fbo == 0) {
        return WEBGL_GL_FRAMEBUFFER_COMPLETE;
    }
    SwFbo *fb = sw_find_fbo(c, c->bound_draw_fbo);
    if (!fb || (fb->color_tex == 0 && fb->depth_rbo == 0)) {
        return WEBGL_GL_FRAMEBUFFER_INCOMPLETE_MISSING;
    }
    return WEBGL_GL_FRAMEBUFFER_COMPLETE;
}

uint32_t webgl_bridge_create_renderbuffer(uint32_t handle) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenRenderbuffers(1, &id);
        return id;
    }
    return c->next_sw_id++;
}

void webgl_bridge_delete_renderbuffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || id == 0 || !is_angle_ctx(c)) {
        return;
    }
    WebGlUint rid = id;
    c->gl.glDeleteRenderbuffers(1, &rid);
}

void webgl_bridge_bind_renderbuffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glBindRenderbuffer(target, id);
}

void webgl_bridge_renderbuffer_storage(
    uint32_t handle,
    uint32_t target,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glRenderbufferStorage(target, internal_format, width, height);
}

// ---- State, Clear, Draw & Offscreen RGBA Readback --------------------------

void webgl_bridge_viewport(uint32_t handle, int32_t x, int32_t y, int32_t w, int32_t h) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glViewport(x, y, w, h);
}

void webgl_bridge_scissor(uint32_t handle, int32_t x, int32_t y, int32_t w, int32_t h) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->scissor_x = x;
    c->scissor_y = y;
    c->scissor_w = w;
    c->scissor_h = h;
    if (is_angle_ctx(c)) {
        c->gl.glScissor(x, y, w, h);
    }
}

void webgl_bridge_clear_color(uint32_t handle, float r, float g, float b, float a) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->clear_r = r;
    c->clear_g = g;
    c->clear_b = b;
    c->clear_a = a;
    if (is_angle_ctx(c)) {
        c->gl.glClearColor(r, g, b, a);
    }
}

void webgl_bridge_clear_depth(uint32_t handle, float depth) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glClearDepthf(depth);
}

void webgl_bridge_clear_stencil(uint32_t handle, int32_t s) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glClearStencil(s);
}

void webgl_bridge_clear(uint32_t handle, uint32_t mask) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (is_angle_ctx(c)) {
        c->gl.glClear(mask);
        return;
    }
    if ((mask & WEBGL_GL_COLOR_BUFFER_BIT) == 0 || !c->sw_rgba || c->bound_draw_fbo != 0) {
        return;
    }

    int64_t x0 = 0;
    int64_t y0 = 0;
    int64_t x1 = (int64_t)c->width;
    int64_t y1 = (int64_t)c->height;
    if (c->scissor_enabled) {
        int64_t sx0 = (int64_t)c->scissor_x;
        int64_t sy0 = (int64_t)c->scissor_y;
        int64_t sx1 = sx0 + (int64_t)c->scissor_w;
        int64_t sy1 = sy0 + (int64_t)c->scissor_h;
        if (sx0 > x0) {
            x0 = sx0;
        }
        if (sy0 > y0) {
            y0 = sy0;
        }
        if (sx1 < x1) {
            x1 = sx1;
        }
        if (sy1 < y1) {
            y1 = sy1;
        }
    }
    if (x0 >= x1 || y0 >= y1) {
        return;
    }

    uint8_t r8 = float_to_u8(c->clear_r);
    uint8_t g8 = float_to_u8(c->clear_g);
    uint8_t b8 = float_to_u8(c->clear_b);
    uint8_t a8 = float_to_u8(c->clear_a);
    for (int64_t y = y0; y < y1; y++) {
        size_t row_off = (size_t)y * (size_t)c->width * 4u;
        for (int64_t x = x0; x < x1; x++) {
            size_t px = row_off + (size_t)x * 4u;
            c->sw_rgba[px + 0] = r8;
            c->sw_rgba[px + 1] = g8;
            c->sw_rgba[px + 2] = b8;
            c->sw_rgba[px + 3] = a8;
        }
    }
}

void webgl_bridge_enable(uint32_t handle, uint32_t cap) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (cap == WEBGL_GL_SCISSOR_TEST) {
        c->scissor_enabled = 1;
    }
    if (is_angle_ctx(c)) {
        c->gl.glEnable(cap);
    }
}

void webgl_bridge_disable(uint32_t handle, uint32_t cap) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (cap == WEBGL_GL_SCISSOR_TEST) {
        c->scissor_enabled = 0;
    }
    if (is_angle_ctx(c)) {
        c->gl.glDisable(cap);
    }
}

void webgl_bridge_blend_func(uint32_t handle, uint32_t sfactor, uint32_t dfactor) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendFunc(sfactor, dfactor);
}

void webgl_bridge_depth_func(uint32_t handle, uint32_t func) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glDepthFunc(func);
}

void webgl_bridge_cull_face(uint32_t handle, uint32_t mode) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glCullFace(mode);
}

void webgl_bridge_front_face(uint32_t handle, uint32_t mode) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glFrontFace(mode);
}

void webgl_bridge_draw_arrays(uint32_t handle, uint32_t mode, int32_t first, int32_t count) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    c->gl.glDrawArrays(mode, first, count);
}

void webgl_bridge_draw_elements(
    uint32_t handle,
    uint32_t mode,
    int32_t  count,
    uint32_t index_type,
    uint64_t offset
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c)) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glDrawElements(mode, count, index_type, ptr);
}

void webgl_bridge_draw_arrays_instanced(
    uint32_t handle,
    uint32_t mode,
    int32_t  first,
    int32_t  count,
    int32_t  instance_count
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c) || !c->gl.glDrawArraysInstanced) {
        return;
    }
    c->gl.glDrawArraysInstanced(mode, first, count, instance_count);
}

void webgl_bridge_draw_elements_instanced(
    uint32_t handle,
    uint32_t mode,
    int32_t  count,
    uint32_t index_type,
    uint64_t offset,
    int32_t  instance_count
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !is_angle_ctx(c) || !c->gl.glDrawElementsInstanced) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glDrawElementsInstanced(mode, count, index_type, ptr, instance_count);
}

int32_t webgl_bridge_read_pixels_rgba(
    uint32_t     handle,
    int32_t      x,
    int32_t      y,
    int32_t      width,
    int32_t      height,
    WebGlBytesRw dst
) {
    BridgeCtx *c = lookup_ctx(handle);
    if (!c || !bytes_rw_valid(dst)) {
        return 0;
    }
    if (x < 0 || y < 0 || width <= 0 || height <= 0) {
        return 0;
    }
    if ((int64_t)x > (int64_t)c->width || (int64_t)width > (int64_t)c->width - (int64_t)x) {
        return 0;
    }
    if ((int64_t)y > (int64_t)c->height || (int64_t)height > (int64_t)c->height - (int64_t)y) {
        return 0;
    }
    size_t req_bytes = 0;
    if (!calc_rgba_bytes((uint32_t)width, (uint32_t)height, &req_bytes)) {
        return 0;
    }
    if ((uint64_t)dst.len < (uint64_t)req_bytes) {
        return 0;
    }

    if (is_angle_ctx(c)) {
        c->gl.glFinish();
        c->gl.glReadPixels(x, y, width, height, WEBGL_GL_RGBA, WEBGL_GL_UNSIGNED_BYTE, dst.data);
        return 1;
    }
    if (!c->sw_rgba) {
        return 0;
    }

    size_t row_bytes = (size_t)width * 4u;
    for (int32_t row = 0; row < height; row++) {
        size_t src_off = ((size_t)(y + row) * (size_t)c->width + (size_t)x) * 4u;
        size_t dst_off = (size_t)row * row_bytes;
        memcpy(dst.data + dst_off, c->sw_rgba + src_off, row_bytes);
    }
    return 1;
}
