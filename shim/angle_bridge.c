// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// shim/angle_bridge.c - C11 dynamic ANGLE (EGL + OpenGL ES 3.0/2.0) bridge
// with automatic deterministic software/null fallback for goose-webgl.

#include "angle_bridge_internal.h"

// Quirk(global_ctx_table): g_ctxs and g_ctx_gen have no mutex protection,
// while g_current_angle_handle is thread-local; context lifecycle calls must
// stay serialized or externally synchronized per process.
// Cost: concurrent create/destroy calls race on slot allocation and reuse.
static BridgeCtx g_ctxs[WEBGL_MAX_CONTEXTS];
static uint32_t  g_ctx_gen[WEBGL_MAX_CONTEXTS];

#if defined(_MSC_VER)
static __declspec(thread) uint32_t g_current_angle_handle = 0;
#elif defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L && !defined(__STDC_NO_THREADS__)
static _Thread_local uint32_t g_current_angle_handle = 0;
#else
static __thread uint32_t g_current_angle_handle = 0;
#endif

// ============================================================================
// Internal slice validation, string, path, and dynamic-library helpers
// ============================================================================

int webgl_internal_bytes_ro_valid(WebGlBytesRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_bytes_rw_valid(WebGlBytesRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_floats_ro_valid(WebGlFloatsRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_floats_rw_valid(WebGlFloatsRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_ints_ro_valid(WebGlIntsRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_ints_rw_valid(WebGlIntsRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_uints_ro_valid(WebGlUintsRo s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_uints_rw_valid(WebGlUintsRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_i64s_rw_valid(WebGlI64sRw s) {
    if (s.len < 0) {
        return 0;
    }
    if (s.len > 0 && s.data == NULL) {
        return 0;
    }
    return 1;
}

int webgl_internal_copy_cstr_bounded(WebGlBytesRo src, char *dst, size_t cap) {
    if (!webgl_internal_bytes_ro_valid(src) || cap == 0) {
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

int webgl_internal_copy_str_to_slice(const char *msg, WebGlBytesRw dst) {
    if (!msg || !webgl_internal_bytes_rw_valid(dst)) {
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

int webgl_internal_calc_rgba_bytes(uint32_t w, uint32_t h, size_t *out_bytes) {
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

uint8_t webgl_internal_float_to_u8(float v) {
    if (v <= 0.0f || !(v == v)) {
        return 0u;
    }
    if (v >= 1.0f) {
        return 255u;
    }
    return (uint8_t)(v * 255.0f + 0.5f);
}

size_t webgl_internal_tex_bpp(uint32_t format, uint32_t pixel_type) {
    if (pixel_type == WEBGL_GL_UNSIGNED_SHORT_4_4_4_4 ||
        pixel_type == WEBGL_GL_UNSIGNED_SHORT_5_5_5_1 ||
        pixel_type == WEBGL_GL_UNSIGNED_SHORT_5_6_5) {
        return 2u;
    }
    if (pixel_type == WEBGL_GL_UNSIGNED_INT_2_10_10_10_REV ||
        pixel_type == WEBGL_GL_UNSIGNED_INT_24_8 ||
        pixel_type == WEBGL_GL_UNSIGNED_INT_10F_11F_11F_REV ||
        pixel_type == WEBGL_GL_UNSIGNED_INT_5_9_9_9_REV) {
        return 4u;
    }
    if (pixel_type == WEBGL_GL_FLOAT_32_UNSIGNED_INT_24_8_REV) {
        return 8u;
    }
    size_t comps = 0u;
    if (format == WEBGL_GL_ALPHA || format == WEBGL_GL_LUMINANCE ||
        format == WEBGL_GL_RED || format == WEBGL_GL_RED_INTEGER ||
        format == WEBGL_GL_DEPTH_COMPONENT) {
        comps = 1u;
    } else if (format == WEBGL_GL_LUMINANCE_ALPHA || format == WEBGL_GL_RG ||
               format == WEBGL_GL_RG_INTEGER || format == WEBGL_GL_DEPTH_STENCIL) {
        comps = 2u;
    } else if (format == WEBGL_GL_RGB || format == WEBGL_GL_RGB_INTEGER) {
        comps = 3u;
    } else if (format == WEBGL_GL_RGBA || format == WEBGL_GL_RGBA_INTEGER) {
        comps = 4u;
    }
    size_t bpc = 0u;
    if (pixel_type == WEBGL_GL_UNSIGNED_BYTE || pixel_type == WEBGL_GL_BYTE) {
        bpc = 1u;
    } else if (pixel_type == WEBGL_GL_UNSIGNED_SHORT || pixel_type == WEBGL_GL_SHORT ||
               pixel_type == WEBGL_GL_HALF_FLOAT || pixel_type == WEBGL_GL_HALF_FLOAT_OES) {
        bpc = 2u;
    } else if (pixel_type == WEBGL_GL_UNSIGNED_INT || pixel_type == WEBGL_GL_INT ||
               pixel_type == WEBGL_GL_FLOAT) {
        bpc = 4u;
    }
    return comps * bpc;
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
    if (n <= 0 || (size_t)n >= cap - 1) {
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
        return NULL;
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
    {
        void *qs = load_lib_sym(egl_lib, "eglQueryString");
        if (qs) {
            memcpy(&api->eglQueryString, &qs, sizeof(api->eglQueryString));
        }
        void *gpd = api->eglGetProcAddress ? api->eglGetProcAddress("eglGetPlatformDisplayEXT") : NULL;
        if (!gpd) {
            gpd = load_lib_sym(egl_lib, "eglGetPlatformDisplayEXT");
        }
        if (gpd) {
            memcpy(&api->eglGetPlatformDisplayEXT, &gpd, sizeof(api->eglGetPlatformDisplayEXT));
        }
    }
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

    // Required GLES 2.0 (WebGL 1.0) symbols
    LOAD_GL_REQ(glGetError);
    LOAD_GL_REQ(glFlush);
    LOAD_GL_REQ(glFinish);
    LOAD_GL_REQ(glHint);
    LOAD_GL_REQ(glGetString);
    LOAD_GL_REQ(glGetBooleanv);
    LOAD_GL_REQ(glGetIntegerv);
    LOAD_GL_REQ(glGetFloatv);
    LOAD_GL_REQ(glIsEnabled);

    LOAD_GL_REQ(glViewport);
    LOAD_GL_REQ(glScissor);
    LOAD_GL_REQ(glDepthRangef);
    LOAD_GL_REQ(glLineWidth);
    LOAD_GL_REQ(glPolygonOffset);
    LOAD_GL_REQ(glSampleCoverage);
    LOAD_GL_REQ(glClearColor);
    LOAD_GL_REQ(glClearDepthf);
    LOAD_GL_REQ(glClearStencil);
    LOAD_GL_REQ(glClear);
    LOAD_GL_REQ(glColorMask);
    LOAD_GL_REQ(glDepthMask);
    LOAD_GL_REQ(glStencilMask);
    LOAD_GL_REQ(glStencilMaskSeparate);
    LOAD_GL_REQ(glEnable);
    LOAD_GL_REQ(glDisable);
    LOAD_GL_REQ(glBlendColor);
    LOAD_GL_REQ(glBlendEquation);
    LOAD_GL_REQ(glBlendEquationSeparate);
    LOAD_GL_REQ(glBlendFunc);
    LOAD_GL_REQ(glBlendFuncSeparate);
    LOAD_GL_REQ(glDepthFunc);
    LOAD_GL_REQ(glCullFace);
    LOAD_GL_REQ(glFrontFace);
    LOAD_GL_REQ(glStencilFunc);
    LOAD_GL_REQ(glStencilFuncSeparate);
    LOAD_GL_REQ(glStencilOp);
    LOAD_GL_REQ(glStencilOpSeparate);
    LOAD_GL_REQ(glPixelStorei);

    LOAD_GL_REQ(glGenBuffers);
    LOAD_GL_REQ(glDeleteBuffers);
    LOAD_GL_REQ(glBindBuffer);
    LOAD_GL_REQ(glBufferData);
    LOAD_GL_REQ(glBufferSubData);
    LOAD_GL_REQ(glGetBufferParameteriv);
    LOAD_GL_REQ(glIsBuffer);

    LOAD_GL_REQ(glCreateShader);
    LOAD_GL_REQ(glDeleteShader);
    LOAD_GL_REQ(glShaderSource);
    LOAD_GL_REQ(glCompileShader);
    LOAD_GL_REQ(glGetShaderiv);
    LOAD_GL_REQ(glGetShaderInfoLog);
    LOAD_GL_REQ(glGetShaderSource);
    LOAD_GL_REQ(glGetShaderPrecisionFormat);
    LOAD_GL_REQ(glIsShader);

    LOAD_GL_REQ(glCreateProgram);
    LOAD_GL_REQ(glDeleteProgram);
    LOAD_GL_REQ(glAttachShader);
    LOAD_GL_REQ(glDetachShader);
    LOAD_GL_REQ(glLinkProgram);
    LOAD_GL_REQ(glValidateProgram);
    LOAD_GL_REQ(glUseProgram);
    LOAD_GL_REQ(glGetProgramiv);
    LOAD_GL_REQ(glGetProgramInfoLog);
    LOAD_GL_REQ(glGetAttachedShaders);
    LOAD_GL_REQ(glIsProgram);
    LOAD_GL_REQ(glBindAttribLocation);
    LOAD_GL_REQ(glGetActiveAttrib);
    LOAD_GL_REQ(glGetAttribLocation);
    LOAD_GL_REQ(glGetActiveUniform);
    LOAD_GL_REQ(glGetUniformLocation);
    LOAD_GL_REQ(glGetUniformfv);
    LOAD_GL_REQ(glGetUniformiv);

    LOAD_GL_REQ(glUniform1f);
    LOAD_GL_REQ(glUniform2f);
    LOAD_GL_REQ(glUniform3f);
    LOAD_GL_REQ(glUniform4f);
    LOAD_GL_REQ(glUniform1i);
    LOAD_GL_REQ(glUniform2i);
    LOAD_GL_REQ(glUniform3i);
    LOAD_GL_REQ(glUniform4i);
    LOAD_GL_REQ(glUniform1fv);
    LOAD_GL_REQ(glUniform2fv);
    LOAD_GL_REQ(glUniform3fv);
    LOAD_GL_REQ(glUniform4fv);
    LOAD_GL_REQ(glUniform1iv);
    LOAD_GL_REQ(glUniform2iv);
    LOAD_GL_REQ(glUniform3iv);
    LOAD_GL_REQ(glUniform4iv);
    LOAD_GL_REQ(glUniformMatrix2fv);
    LOAD_GL_REQ(glUniformMatrix3fv);
    LOAD_GL_REQ(glUniformMatrix4fv);

    LOAD_GL_REQ(glGenTextures);
    LOAD_GL_REQ(glDeleteTextures);
    LOAD_GL_REQ(glActiveTexture);
    LOAD_GL_REQ(glBindTexture);
    LOAD_GL_REQ(glIsTexture);
    LOAD_GL_REQ(glTexImage2D);
    LOAD_GL_REQ(glTexSubImage2D);
    LOAD_GL_REQ(glCopyTexImage2D);
    LOAD_GL_REQ(glCopyTexSubImage2D);
    LOAD_GL_REQ(glCompressedTexImage2D);
    LOAD_GL_REQ(glCompressedTexSubImage2D);
    LOAD_GL_REQ(glTexParameteri);
    LOAD_GL_REQ(glTexParameterf);
    LOAD_GL_REQ(glGetTexParameteriv);
    LOAD_GL_REQ(glGetTexParameterfv);
    LOAD_GL_REQ(glGenerateMipmap);

    LOAD_GL_REQ(glEnableVertexAttribArray);
    LOAD_GL_REQ(glDisableVertexAttribArray);
    LOAD_GL_REQ(glVertexAttribPointer);
    LOAD_GL_REQ(glVertexAttrib1f);
    LOAD_GL_REQ(glVertexAttrib2f);
    LOAD_GL_REQ(glVertexAttrib3f);
    LOAD_GL_REQ(glVertexAttrib4f);
    LOAD_GL_REQ(glVertexAttrib1fv);
    LOAD_GL_REQ(glVertexAttrib2fv);
    LOAD_GL_REQ(glVertexAttrib3fv);
    LOAD_GL_REQ(glVertexAttrib4fv);
    LOAD_GL_REQ(glGetVertexAttribfv);
    LOAD_GL_REQ(glGetVertexAttribiv);
    LOAD_GL_REQ(glGetVertexAttribPointerv);

    LOAD_GL_REQ(glGenFramebuffers);
    LOAD_GL_REQ(glDeleteFramebuffers);
    LOAD_GL_REQ(glBindFramebuffer);
    LOAD_GL_REQ(glIsFramebuffer);
    LOAD_GL_REQ(glFramebufferTexture2D);
    LOAD_GL_REQ(glFramebufferRenderbuffer);
    LOAD_GL_REQ(glCheckFramebufferStatus);
    LOAD_GL_REQ(glGetFramebufferAttachmentParameteriv);

    LOAD_GL_REQ(glGenRenderbuffers);
    LOAD_GL_REQ(glDeleteRenderbuffers);
    LOAD_GL_REQ(glBindRenderbuffer);
    LOAD_GL_REQ(glIsRenderbuffer);
    LOAD_GL_REQ(glRenderbufferStorage);
    LOAD_GL_REQ(glGetRenderbufferParameteriv);

    LOAD_GL_REQ(glDrawArrays);
    LOAD_GL_REQ(glDrawElements);
    LOAD_GL_REQ(glReadPixels);

    // Optional GLES 3.0 (WebGL 2.0) symbols
    LOAD_GL_OPT(glGetStringi);
    LOAD_GL_OPT(glGetInteger64v);
    LOAD_GL_OPT(glGetIntegeri_v);
    LOAD_GL_OPT(glGetInteger64i_v);
    LOAD_GL_OPT(glGetInternalformativ);

    LOAD_GL_OPT(glBindBufferBase);
    LOAD_GL_OPT(glBindBufferRange);
    LOAD_GL_OPT(glCopyBufferSubData);
    LOAD_GL_OPT(glMapBufferRange);
    LOAD_GL_OPT(glUnmapBuffer);

    LOAD_GL_OPT(glGenVertexArrays);
    LOAD_GL_OPT(glDeleteVertexArrays);
    LOAD_GL_OPT(glBindVertexArray);
    LOAD_GL_OPT(glIsVertexArray);
    LOAD_GL_OPT(glVertexAttribIPointer);
    LOAD_GL_OPT(glVertexAttribDivisor);
    LOAD_GL_OPT(glVertexAttribI4i);
    LOAD_GL_OPT(glVertexAttribI4ui);
    LOAD_GL_OPT(glVertexAttribI4iv);
    LOAD_GL_OPT(glVertexAttribI4uiv);
    LOAD_GL_OPT(glGetVertexAttribIiv);
    LOAD_GL_OPT(glGetVertexAttribIuiv);

    LOAD_GL_OPT(glDrawArraysInstanced);
    LOAD_GL_OPT(glDrawElementsInstanced);
    LOAD_GL_OPT(glDrawRangeElements);

    LOAD_GL_OPT(glUniform1ui);
    LOAD_GL_OPT(glUniform2ui);
    LOAD_GL_OPT(glUniform3ui);
    LOAD_GL_OPT(glUniform4ui);
    LOAD_GL_OPT(glUniform1uiv);
    LOAD_GL_OPT(glUniform2uiv);
    LOAD_GL_OPT(glUniform3uiv);
    LOAD_GL_OPT(glUniform4uiv);
    LOAD_GL_OPT(glUniformMatrix2x3fv);
    LOAD_GL_OPT(glUniformMatrix3x2fv);
    LOAD_GL_OPT(glUniformMatrix2x4fv);
    LOAD_GL_OPT(glUniformMatrix4x2fv);
    LOAD_GL_OPT(glUniformMatrix3x4fv);
    LOAD_GL_OPT(glUniformMatrix4x3fv);
    LOAD_GL_OPT(glGetUniformuiv);
    LOAD_GL_OPT(glGetUniformIndices);
    LOAD_GL_OPT(glGetActiveUniformsiv);
    LOAD_GL_OPT(glGetUniformBlockIndex);
    LOAD_GL_OPT(glGetActiveUniformBlockiv);
    LOAD_GL_OPT(glGetActiveUniformBlockName);
    LOAD_GL_OPT(glUniformBlockBinding);
    LOAD_GL_OPT(glGetFragDataLocation);

    LOAD_GL_OPT(glTexStorage2D);
    LOAD_GL_OPT(glTexStorage3D);
    LOAD_GL_OPT(glTexImage3D);
    LOAD_GL_OPT(glTexSubImage3D);
    LOAD_GL_OPT(glCopyTexSubImage3D);
    LOAD_GL_OPT(glCompressedTexImage3D);
    LOAD_GL_OPT(glCompressedTexSubImage3D);

    LOAD_GL_OPT(glGenSamplers);
    LOAD_GL_OPT(glDeleteSamplers);
    LOAD_GL_OPT(glBindSampler);
    LOAD_GL_OPT(glIsSampler);
    LOAD_GL_OPT(glSamplerParameteri);
    LOAD_GL_OPT(glSamplerParameterf);
    LOAD_GL_OPT(glGetSamplerParameteriv);
    LOAD_GL_OPT(glGetSamplerParameterfv);

    LOAD_GL_OPT(glRenderbufferStorageMultisample);
    LOAD_GL_OPT(glFramebufferTextureLayer);
    LOAD_GL_OPT(glBlitFramebuffer);
    LOAD_GL_OPT(glDrawBuffers);
    LOAD_GL_OPT(glReadBuffer);
    LOAD_GL_OPT(glClearBufferfv);
    LOAD_GL_OPT(glClearBufferiv);
    LOAD_GL_OPT(glClearBufferuiv);
    LOAD_GL_OPT(glClearBufferfi);
    LOAD_GL_OPT(glInvalidateFramebuffer);
    LOAD_GL_OPT(glInvalidateSubFramebuffer);

    LOAD_GL_OPT(glGenQueries);
    LOAD_GL_OPT(glDeleteQueries);
    LOAD_GL_OPT(glIsQuery);
    LOAD_GL_OPT(glBeginQuery);
    LOAD_GL_OPT(glEndQuery);
    LOAD_GL_OPT(glGetQueryiv);
    LOAD_GL_OPT(glGetQueryObjectuiv);

    LOAD_GL_OPT(glFenceSync);
    LOAD_GL_OPT(glIsSync);
    LOAD_GL_OPT(glDeleteSync);
    LOAD_GL_OPT(glClientWaitSync);
    LOAD_GL_OPT(glWaitSync);
    LOAD_GL_OPT(glGetSynciv);

    LOAD_GL_OPT(glGenTransformFeedbacks);
    LOAD_GL_OPT(glDeleteTransformFeedbacks);
    LOAD_GL_OPT(glBindTransformFeedback);
    LOAD_GL_OPT(glIsTransformFeedback);
    LOAD_GL_OPT(glBeginTransformFeedback);
    LOAD_GL_OPT(glEndTransformFeedback);
    LOAD_GL_OPT(glPauseTransformFeedback);
    LOAD_GL_OPT(glResumeTransformFeedback);
    LOAD_GL_OPT(glTransformFeedbackVaryings);
    LOAD_GL_OPT(glGetTransformFeedbackVarying);

    // Optional GLES / ANGLE / WebGL extension symbols
    LOAD_GL_OPT(glRequestExtensionANGLE);
    LOAD_GL_OPT(glQueryCounterEXT);
    LOAD_GL_OPT(glGetQueryObjectui64vEXT);
    LOAD_GL_OPT(glMultiDrawArraysANGLE);
    LOAD_GL_OPT(glMultiDrawElementsANGLE);
    LOAD_GL_OPT(glMultiDrawArraysInstancedANGLE);
    LOAD_GL_OPT(glMultiDrawElementsInstancedANGLE);
    LOAD_GL_OPT(glGenVertexArraysOES);
    LOAD_GL_OPT(glDeleteVertexArraysOES);
    LOAD_GL_OPT(glBindVertexArrayOES);
    LOAD_GL_OPT(glIsVertexArrayOES);
    LOAD_GL_OPT(glVertexAttribDivisorANGLE);
    LOAD_GL_OPT(glDrawArraysInstancedANGLE);
    LOAD_GL_OPT(glDrawElementsInstancedANGLE);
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
// Context lookup & software resource table helpers
// ============================================================================

static BridgeCtx *lookup_ctx_raw(uint32_t handle) {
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

// Defense(egl_current_cache): verifies active slot and generation before
// skipping redundant eglMakeCurrent calls via thread-local handle tracking.
// Cost: stale or wrong-context EGL bindings route GL calls to another surface.
BridgeCtx *webgl_internal_lookup_ctx(uint32_t handle) {
    BridgeCtx *c = lookup_ctx_raw(handle);
    if (!c) {
        return NULL;
    }
    if (webgl_internal_is_angle_ctx(c) &&
        g_current_angle_handle != handle &&
        c->egl_dpy != WEBGL_EGL_NO_DISPLAY &&
        c->egl_ctx != WEBGL_EGL_NO_CONTEXT &&
        c->egl_surf != WEBGL_EGL_NO_SURFACE &&
        c->egl.eglMakeCurrent) {
        if (c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) == WEBGL_EGL_TRUE) {
            g_current_angle_handle = handle;
        }
    }
    return c;
}

int webgl_internal_is_angle_ctx(const BridgeCtx *c) {
    return c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3 || c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2;
}

static int sw_init_tables(BridgeCtx *c, int full_sw) {
    c->sw_syncs   = (SwSync *)calloc(WEBGL_MAX_SW_SYNCS, sizeof(SwSync));
    c->sw_buffers = (SwBuffer *)calloc(WEBGL_MAX_SW_BUFFERS, sizeof(SwBuffer));
    c->sw_vaos    = (SwVao *)calloc(WEBGL_MAX_SW_VAOS, sizeof(SwVao));
    if (!c->sw_syncs || !c->sw_buffers || !c->sw_vaos) {
        return 0;
    }
    if (!full_sw) {
        return 1;
    }
    c->sw_textures = (SwTexture *)calloc(WEBGL_MAX_SW_TEXTURES, sizeof(SwTexture));
    c->sw_shaders  = (SwShader *)calloc(WEBGL_MAX_SW_SHADERS, sizeof(SwShader));
    c->sw_programs = (SwProgram *)calloc(WEBGL_MAX_SW_PROGRAMS, sizeof(SwProgram));
    c->sw_fbos     = (SwFbo *)calloc(WEBGL_MAX_SW_FBOS, sizeof(SwFbo));
    c->sw_rbos     = (SwRbo *)calloc(WEBGL_MAX_SW_RBOS, sizeof(SwRbo));
    c->sw_samplers = (SwSampler *)calloc(WEBGL_MAX_SW_SAMPLERS, sizeof(SwSampler));
    c->sw_queries  = (SwQuery *)calloc(WEBGL_MAX_SW_QUERIES, sizeof(SwQuery));
    c->sw_tfbs     = (SwTfb *)calloc(WEBGL_MAX_SW_TFBS, sizeof(SwTfb));
    if (!c->sw_textures || !c->sw_shaders || !c->sw_programs ||
        !c->sw_fbos || !c->sw_rbos || !c->sw_samplers ||
        !c->sw_queries || !c->sw_tfbs) {
        return 0;
    }
    return 1;
}

static void sw_teardown(BridgeCtx *c) {
    free(c->sw_rgba);
    c->sw_rgba = NULL;
    c->sw_rgba_bytes = 0;

    if (c->sw_buffers) {
        for (uint32_t i = 0; i < WEBGL_MAX_SW_BUFFERS; i++) {
            free(c->sw_buffers[i].data);
        }
        free(c->sw_buffers);
        c->sw_buffers = NULL;
    }
    if (c->sw_textures) {
        for (uint32_t i = 0; i < WEBGL_MAX_SW_TEXTURES; i++) {
            free(c->sw_textures[i].rgba);
        }
        free(c->sw_textures);
        c->sw_textures = NULL;
    }
    if (c->sw_shaders) {
        for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
            free(c->sw_shaders[i].source);
        }
        free(c->sw_shaders);
        c->sw_shaders = NULL;
    }
    free(c->sw_programs);
    c->sw_programs = NULL;
    free(c->sw_vaos);
    c->sw_vaos = NULL;
    free(c->sw_fbos);
    c->sw_fbos = NULL;
    free(c->sw_rbos);
    c->sw_rbos = NULL;
    free(c->sw_samplers);
    c->sw_samplers = NULL;
    free(c->sw_queries);
    c->sw_queries = NULL;
    free(c->sw_syncs);
    c->sw_syncs = NULL;
    free(c->sw_tfbs);
    c->sw_tfbs = NULL;
}

SwBuffer *webgl_internal_sw_find_buffer(BridgeCtx *c, uint32_t id) {
    if (!c->sw_buffers || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_BUFFERS; i++) {
        if (c->sw_buffers[i].active && c->sw_buffers[i].id == id) {
            return &c->sw_buffers[i];
        }
    }
    return NULL;
}

SwBuffer *webgl_internal_sw_bound_buffer(BridgeCtx *c, uint32_t target) {
    uint32_t id = 0;
    if (target == WEBGL_GL_ARRAY_BUFFER) {
        id = c->bound_array_buf;
    } else if (target == WEBGL_GL_ELEMENT_ARRAY_BUFFER) {
        if (c->bound_vao != 0) {
            SwVao *v = webgl_internal_sw_find_vao(c, c->bound_vao);
            id = v ? v->ebo_id : 0u;
        } else {
            id = c->bound_element_buf;
        }
    } else if (target == WEBGL_GL_UNIFORM_BUFFER) {
        id = c->bound_uniform_buf;
    } else if (target == WEBGL_GL_COPY_READ_BUFFER) {
        id = c->bound_copy_read_buf;
    } else if (target == WEBGL_GL_COPY_WRITE_BUFFER) {
        id = c->bound_copy_write_buf;
    } else if (target == WEBGL_GL_PIXEL_PACK_BUFFER) {
        id = c->bound_pixel_pack_buf;
    } else if (target == WEBGL_GL_PIXEL_UNPACK_BUFFER) {
        id = c->bound_pixel_unpack_buf;
    } else if (target == WEBGL_GL_TRANSFORM_FEEDBACK_BUFFER) {
        id = c->bound_tfb_buf;
    }
    return webgl_internal_sw_find_buffer(c, id);
}

SwTexture *webgl_internal_sw_find_texture(BridgeCtx *c, uint32_t id) {
    if (!c->sw_textures || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_TEXTURES; i++) {
        if (c->sw_textures[i].active && c->sw_textures[i].id == id) {
            return &c->sw_textures[i];
        }
    }
    return NULL;
}

SwTexture *webgl_internal_sw_bound_texture(BridgeCtx *c, uint32_t target) {
    uint32_t u = c->active_tex_unit < 32u ? c->active_tex_unit : 0u;
    uint32_t id = 0;
    if (target == WEBGL_GL_TEXTURE_2D) {
        id = c->bound_tex_2d[u];
    } else if (target == WEBGL_GL_TEXTURE_CUBE_MAP ||
               (target >= WEBGL_GL_TEXTURE_CUBE_MAP_POSITIVE_X &&
                target <= WEBGL_GL_TEXTURE_CUBE_MAP_NEGATIVE_Z)) {
        id = c->bound_tex_cube[u];
    } else if (target == WEBGL_GL_TEXTURE_3D) {
        id = c->bound_tex_3d[u];
    } else if (target == WEBGL_GL_TEXTURE_2D_ARRAY) {
        id = c->bound_tex_2d_array[u];
    }
    return webgl_internal_sw_find_texture(c, id);
}

SwShader *webgl_internal_sw_find_shader(BridgeCtx *c, uint32_t id) {
    if (!c->sw_shaders || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
        if (c->sw_shaders[i].active && c->sw_shaders[i].id == id) {
            return &c->sw_shaders[i];
        }
    }
    return NULL;
}

SwProgram *webgl_internal_sw_find_program(BridgeCtx *c, uint32_t id) {
    if (!c->sw_programs || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_PROGRAMS; i++) {
        if (c->sw_programs[i].active && c->sw_programs[i].id == id) {
            return &c->sw_programs[i];
        }
    }
    return NULL;
}

SwVao *webgl_internal_sw_find_vao(BridgeCtx *c, uint32_t id) {
    if (!c->sw_vaos || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_VAOS; i++) {
        if (c->sw_vaos[i].active && c->sw_vaos[i].id == id) {
            return &c->sw_vaos[i];
        }
    }
    return NULL;
}

SwFbo *webgl_internal_sw_find_fbo(BridgeCtx *c, uint32_t id) {
    if (!c->sw_fbos || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_FBOS; i++) {
        if (c->sw_fbos[i].active && c->sw_fbos[i].id == id) {
            return &c->sw_fbos[i];
        }
    }
    return NULL;
}

SwRbo *webgl_internal_sw_find_rbo(BridgeCtx *c, uint32_t id) {
    if (!c->sw_rbos || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_RBOS; i++) {
        if (c->sw_rbos[i].active && c->sw_rbos[i].id == id) {
            return &c->sw_rbos[i];
        }
    }
    return NULL;
}

SwSampler *webgl_internal_sw_find_sampler(BridgeCtx *c, uint32_t id) {
    if (!c->sw_samplers || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SAMPLERS; i++) {
        if (c->sw_samplers[i].active && c->sw_samplers[i].id == id) {
            return &c->sw_samplers[i];
        }
    }
    return NULL;
}

SwQuery *webgl_internal_sw_find_query(BridgeCtx *c, uint32_t id) {
    if (!c->sw_queries || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_QUERIES; i++) {
        if (c->sw_queries[i].active && c->sw_queries[i].id == id) {
            return &c->sw_queries[i];
        }
    }
    return NULL;
}

SwSync *webgl_internal_sw_find_sync(BridgeCtx *c, uint32_t id) {
    if (!c->sw_syncs || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SYNCS; i++) {
        if (c->sw_syncs[i].active && c->sw_syncs[i].id == id) {
            return &c->sw_syncs[i];
        }
    }
    return NULL;
}

SwTfb *webgl_internal_sw_find_tfb(BridgeCtx *c, uint32_t id) {
    if (!c->sw_tfbs || id == 0) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_TFBS; i++) {
        if (c->sw_tfbs[i].active && c->sw_tfbs[i].id == id) {
            return &c->sw_tfbs[i];
        }
    }
    return NULL;
}

SwQuery *webgl_internal_sw_alloc_query(BridgeCtx *c, uint32_t *out_id) {
    if (!c->sw_queries) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_QUERIES; i++) {
        if (!c->sw_queries[i].active) {
            memset(&c->sw_queries[i], 0, sizeof(c->sw_queries[i]));
            c->sw_queries[i].active = 1;
            c->sw_queries[i].id = c->next_sw_id++;
            if (out_id) {
                *out_id = c->sw_queries[i].id;
            }
            return &c->sw_queries[i];
        }
    }
    return NULL;
}

SwSync *webgl_internal_sw_alloc_sync(BridgeCtx *c, uint32_t *out_id) {
    if (!c->sw_syncs) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SYNCS; i++) {
        if (!c->sw_syncs[i].active) {
            memset(&c->sw_syncs[i], 0, sizeof(c->sw_syncs[i]));
            c->sw_syncs[i].active = 1;
            c->sw_syncs[i].id = c->next_sw_id++;
            if (out_id) {
                *out_id = c->sw_syncs[i].id;
            }
            return &c->sw_syncs[i];
        }
    }
    return NULL;
}

SwTfb *webgl_internal_sw_alloc_tfb(BridgeCtx *c, uint32_t *out_id) {
    if (!c->sw_tfbs) {
        return NULL;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_TFBS; i++) {
        if (!c->sw_tfbs[i].active) {
            memset(&c->sw_tfbs[i], 0, sizeof(c->sw_tfbs[i]));
            c->sw_tfbs[i].active = 1;
            c->sw_tfbs[i].id = c->next_sw_id++;
            if (out_id) {
                *out_id = c->sw_tfbs[i].id;
            }
            return &c->sw_tfbs[i];
        }
    }
    return NULL;
}

static int is_ident_char(char ch) {
    return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
           (ch >= '0' && ch <= '9') || ch == '_';
}

int webgl_internal_source_contains_ident(const char *src, size_t src_len, const char *name, size_t name_len) {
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

int32_t webgl_internal_sw_hash_location(const char *name, size_t len) {
    uint32_t h = 2166136261u;
    for (size_t i = 0; i < len; i++) {
        h ^= (uint8_t)name[i];
        h *= 16777619u;
    }
    return (int32_t)(h & 0x7FFFu);
}

// ============================================================================
// Shadow EBO/VAO helpers, MSAA default FBO resolve, and CPU pixel unpack
// ============================================================================

static uint32_t sw_current_ebo_id(BridgeCtx *c) {
    if (c->bound_vao != 0) {
        SwVao *v = webgl_internal_sw_find_vao(c, c->bound_vao);
        return v ? v->ebo_id : 0u;
    }
    return c->bound_element_buf;
}

static SwBuffer *sw_ensure_shadow_buffer(BridgeCtx *c, uint32_t id) {
    if (!c->sw_buffers || id == 0) {
        return NULL;
    }
    SwBuffer *existing = webgl_internal_sw_find_buffer(c, id);
    if (existing) {
        return existing;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_BUFFERS; i++) {
        if (!c->sw_buffers[i].active) {
            memset(&c->sw_buffers[i], 0, sizeof(c->sw_buffers[i]));
            c->sw_buffers[i].active = 1;
            c->sw_buffers[i].id = id;
            return &c->sw_buffers[i];
        }
    }
    return NULL;
}

static SwVao *sw_ensure_shadow_vao(BridgeCtx *c, uint32_t id) {
    if (!c->sw_vaos || id == 0) {
        return NULL;
    }
    SwVao *existing = webgl_internal_sw_find_vao(c, id);
    if (existing) {
        return existing;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_VAOS; i++) {
        if (!c->sw_vaos[i].active) {
            memset(&c->sw_vaos[i], 0, sizeof(c->sw_vaos[i]));
            c->sw_vaos[i].active = 1;
            c->sw_vaos[i].id = id;
            return &c->sw_vaos[i];
        }
    }
    return NULL;
}

WebGlUint webgl_internal_default_draw_fbo(const BridgeCtx *c) {
    if (!c) {
        return 0u;
    }
    return (c->default_msaa_active && c->default_msaa_fbo != 0) ? c->default_msaa_fbo : c->default_fbo;
}

WebGlUint webgl_internal_default_read_fbo(const BridgeCtx *c) {
    if (!c) {
        return 0u;
    }
    return c->default_fbo;
}

void webgl_internal_resolve_default_fbo(BridgeCtx *c) {
    if (!c || !webgl_internal_is_angle_ctx(c) || !c->default_msaa_active ||
        c->default_msaa_fbo == 0 || c->default_fbo == 0 || !c->gl.glBlitFramebuffer) {
        return;
    }
    WebGlInt prev_draw_fbo = 0;
    WebGlInt prev_read_fbo = 0;
    c->gl.glGetIntegerv(WEBGL_GL_DRAW_FRAMEBUFFER_BINDING, &prev_draw_fbo);
    c->gl.glGetIntegerv(WEBGL_GL_READ_FRAMEBUFFER_BINDING, &prev_read_fbo);

    int had_scissor = c->scissor_enabled;
    if (had_scissor) {
        c->gl.glDisable(WEBGL_GL_SCISSOR_TEST);
    }
    int need_color_mask = !(c->color_mask[0] && c->color_mask[1] && c->color_mask[2] && c->color_mask[3]);
    if (need_color_mask) {
        c->gl.glColorMask(1u, 1u, 1u, 1u);
    }

    c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, c->default_msaa_fbo);
    c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, c->default_fbo);
    c->gl.glBlitFramebuffer(
        0, 0, (WebGlInt)c->width, (WebGlInt)c->height,
        0, 0, (WebGlInt)c->width, (WebGlInt)c->height,
        WEBGL_GL_COLOR_BUFFER_BIT,
        WEBGL_GL_NEAREST
    );

    c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, (WebGlUint)prev_draw_fbo);
    c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, (WebGlUint)prev_read_fbo);
    if (need_color_mask) {
        c->gl.glColorMask(
            c->color_mask[0] ? 1u : 0u,
            c->color_mask[1] ? 1u : 0u,
            c->color_mask[2] ? 1u : 0u,
            c->color_mask[3] ? 1u : 0u
        );
    }
    if (had_scissor) {
        c->gl.glEnable(WEBGL_GL_SCISSOR_TEST);
    }
}

static void premultiply_row(uint8_t *row, uint32_t width, uint32_t format, int premul_kind) {
    if (premul_kind == 1 && format == WEBGL_GL_RGBA) {
        for (uint32_t x = 0; x < width; x++) {
            uint8_t *p = row + (size_t)x * 4u;
            uint32_t a = p[3];
            p[0] = (uint8_t)(((uint32_t)p[0] * a + 127u) / 255u);
            p[1] = (uint8_t)(((uint32_t)p[1] * a + 127u) / 255u);
            p[2] = (uint8_t)(((uint32_t)p[2] * a + 127u) / 255u);
        }
    } else if (premul_kind == 1 && format == WEBGL_GL_LUMINANCE_ALPHA) {
        for (uint32_t x = 0; x < width; x++) {
            uint8_t *p = row + (size_t)x * 2u;
            p[0] = (uint8_t)(((uint32_t)p[0] * (uint32_t)p[1] + 127u) / 255u);
        }
    } else if (premul_kind == 2 && format == WEBGL_GL_RGBA) {
        for (uint32_t x = 0; x < width; x++) {
            float px[4];
            memcpy(px, row + (size_t)x * 16u, 16u);
            px[0] *= px[3];
            px[1] *= px[3];
            px[2] *= px[3];
            memcpy(row + (size_t)x * 16u, px, 16u);
        }
    }
}

uint8_t *webgl_internal_prepare_unpack_pixels_ex(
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
) {
    if (out_allocated) {
        *out_allocated = 0;
    }
    if (!c || !src || src_len == 0 || width == 0 || height == 0 || depth == 0) {
        return NULL;
    }
    int flip_y = c->unpack_flip_y ? 1 : 0;
    int premul_kind = 0;
    if (c->unpack_premultiply_alpha) {
        if (pixel_type == WEBGL_GL_UNSIGNED_BYTE &&
            (format == WEBGL_GL_RGBA || format == WEBGL_GL_LUMINANCE_ALPHA)) {
            premul_kind = 1;
        } else if (pixel_type == WEBGL_GL_FLOAT && format == WEBGL_GL_RGBA) {
            premul_kind = 2;
        }
    }
    if (!flip_y && premul_kind == 0) {
        return NULL;
    }
    uint64_t bpp = (uint64_t)webgl_internal_tex_bpp(format, pixel_type);
    if (bpp == 0) {
        return NULL;
    }
    uint64_t align = (c->unpack_alignment == 1 || c->unpack_alignment == 2 ||
                      c->unpack_alignment == 4 || c->unpack_alignment == 8)
        ? (uint64_t)(uint32_t)c->unpack_alignment : 4u;
    uint64_t row_pixels = (c->unpack_row_length > 0) ? (uint64_t)(uint32_t)c->unpack_row_length : (uint64_t)width;
    uint64_t img_height = (is_3d && c->unpack_image_height > 0)
        ? (uint64_t)(uint32_t)c->unpack_image_height : (uint64_t)height;
    uint64_t skip_px = (c->unpack_skip_pixels > 0) ? (uint64_t)(uint32_t)c->unpack_skip_pixels : 0u;
    uint64_t skip_rows = (c->unpack_skip_rows > 0) ? (uint64_t)(uint32_t)c->unpack_skip_rows : 0u;
    uint64_t skip_imgs = (is_3d && c->unpack_skip_images > 0)
        ? (uint64_t)(uint32_t)c->unpack_skip_images : 0u;

    uint64_t max_bytes = (uint64_t)src_len;
    if ((uint64_t)width > max_bytes / bpp || row_pixels > max_bytes / bpp) {
        return NULL;
    }
    uint64_t row_raw = (uint64_t)width * bpp;
    uint64_t row_unaligned = row_pixels * bpp;
    if (row_unaligned > UINT64_MAX - align) {
        return NULL;
    }
    uint64_t row_stride = ((row_unaligned + align - 1u) / align) * align;
    if (row_stride == 0) {
        return NULL;
    }
    if (is_3d && img_height > UINT64_MAX / row_stride) {
        return NULL;
    }
    uint64_t slice_stride = is_3d ? (row_stride * img_height) : 0u;

    if (skip_px > (uint64_t)src_len / bpp) {
        return NULL;
    }
    uint64_t skip_px_bytes = skip_px * bpp;
    if (skip_rows > (uint64_t)src_len / row_stride) {
        return NULL;
    }
    uint64_t skip_rows_bytes = skip_rows * row_stride;
    if (skip_imgs > 0 && (slice_stride == 0 || skip_imgs > (uint64_t)src_len / slice_stride)) {
        return NULL;
    }
    uint64_t skip_imgs_bytes = skip_imgs * slice_stride;
    if (skip_imgs_bytes > (uint64_t)src_len ||
        skip_rows_bytes > (uint64_t)src_len - skip_imgs_bytes ||
        skip_px_bytes > (uint64_t)src_len - skip_imgs_bytes - skip_rows_bytes) {
        return NULL;
    }
    uint64_t base_off = skip_imgs_bytes + skip_rows_bytes + skip_px_bytes;
    uint64_t rem = (uint64_t)src_len - base_off;
    if (depth > 1 && (slice_stride == 0 || (uint64_t)(depth - 1u) > rem / slice_stride)) {
        return NULL;
    }
    uint64_t last_z_off = (uint64_t)(depth - 1u) * slice_stride;
    if (last_z_off > rem) {
        return NULL;
    }
    rem -= last_z_off;
    if (height > 1 && (uint64_t)(height - 1u) > rem / row_stride) {
        return NULL;
    }
    uint64_t last_y_off = (uint64_t)(height - 1u) * row_stride;
    if (last_y_off > rem || row_raw > rem - last_y_off) {
        return NULL;
    }

    // Tightly packed output buffer: width * height * depth * bpp
    if ((uint64_t)height > (uint64_t)WEBGL_MAX_FB_BYTES / row_raw) {
        return NULL;
    }
    uint64_t dst_slice_stride = row_raw * (uint64_t)height;
    if ((uint64_t)depth > (uint64_t)WEBGL_MAX_FB_BYTES / dst_slice_stride) {
        return NULL;
    }
    uint64_t out_bytes = dst_slice_stride * (uint64_t)depth;
    if (out_bytes == 0 || out_bytes > (uint64_t)SIZE_MAX) {
        return NULL;
    }

    uint8_t *out = (uint8_t *)malloc((size_t)out_bytes);
    if (!out) {
        return NULL;
    }
    for (uint32_t z = 0; z < depth; z++) {
        uint64_t src_z_off = base_off + (uint64_t)z * slice_stride;
        uint64_t dst_z_off = (uint64_t)z * dst_slice_stride;
        for (uint32_t y = 0; y < height; y++) {
            uint32_t src_y = flip_y ? (height - 1u - y) : y;
            size_t src_off = (size_t)(src_z_off + (uint64_t)src_y * row_stride);
            size_t dst_off = (size_t)(dst_z_off + (uint64_t)y * row_raw);
            memcpy(out + dst_off, src + src_off, (size_t)row_raw);
            if (premul_kind != 0) {
                premultiply_row(out + dst_off, width, format, premul_kind);
            }
        }
    }
    if (out_allocated) {
        *out_allocated = 1;
    }
    return out;
}

uint8_t *webgl_internal_prepare_unpack_pixels(
    const BridgeCtx *c,
    uint32_t         width,
    uint32_t         height,
    uint32_t         depth,
    uint32_t         format,
    uint32_t         pixel_type,
    const uint8_t   *src,
    size_t           src_len,
    int             *out_allocated
) {
    return webgl_internal_prepare_unpack_pixels_ex(
        c, width, height, depth, format, pixel_type, src, src_len, (depth > 1u) ? 1 : 0, out_allocated
    );
}

void webgl_internal_push_tight_unpack(const BridgeCtx *c, int is_3d) {
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->unpack_alignment != 1) {
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_ALIGNMENT, 1);
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) {
        if (c->unpack_row_length != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, 0);
        }
        if (c->unpack_skip_pixels != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, 0);
        }
        if (c->unpack_skip_rows != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, 0);
        }
        if (is_3d) {
            if (c->unpack_image_height != 0) {
                c->gl.glPixelStorei(WEBGL_GL_UNPACK_IMAGE_HEIGHT, 0);
            }
            if (c->unpack_skip_images != 0) {
                c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_IMAGES, 0);
            }
        }
    }
}

void webgl_internal_pop_tight_unpack(const BridgeCtx *c, int is_3d) {
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->unpack_alignment != 1) {
        c->gl.glPixelStorei(WEBGL_GL_UNPACK_ALIGNMENT, c->unpack_alignment);
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) {
        if (c->unpack_row_length != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, c->unpack_row_length);
        }
        if (c->unpack_skip_pixels != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, c->unpack_skip_pixels);
        }
        if (c->unpack_skip_rows != 0) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, c->unpack_skip_rows);
        }
        if (is_3d) {
            if (c->unpack_image_height != 0) {
                c->gl.glPixelStorei(WEBGL_GL_UNPACK_IMAGE_HEIGHT, c->unpack_image_height);
            }
            if (c->unpack_skip_images != 0) {
                c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_IMAGES, c->unpack_skip_images);
            }
        }
    }
}

// ============================================================================
// ANGLE offscreen FBO lifecycle & EGL hardening
// ============================================================================

static int egl_has_extension(const char *exts, const char *needle) {
    if (!exts || !needle || needle[0] == '\0') {
        return 0;
    }
    size_t nlen = strlen(needle);
    const char *p = exts;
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

static void drain_gl_errors(const BridgeCtx *c) {
    if (!c || !c->gl.glGetError) {
        return;
    }
    for (int i = 0; i < 16; i++) {
        if (c->gl.glGetError() == WEBGL_GL_NO_ERROR) {
            break;
        }
    }
}

static void angle_delete_default_fbos(BridgeCtx *c) {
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
    if (c->default_msaa_fbo != 0) {
        c->gl.glDeleteFramebuffers(1, &c->default_msaa_fbo);
        c->default_msaa_fbo = 0;
    }
    if (c->default_msaa_color_rbo != 0) {
        c->gl.glDeleteRenderbuffers(1, &c->default_msaa_color_rbo);
        c->default_msaa_color_rbo = 0;
    }
    if (c->default_msaa_depth_rbo != 0) {
        c->gl.glDeleteRenderbuffers(1, &c->default_msaa_depth_rbo);
        c->default_msaa_depth_rbo = 0;
    }
    c->default_msaa_active = 0;
    c->default_msaa_samples = 0;
}

static WebGlEnum angle_attach_depth_stencil_rbo(
    BridgeCtx *c,
    WebGlUint *out_rbo,
    uint32_t   w,
    uint32_t   h,
    int        use_es3,
    int32_t    samples,
    int        want_depth,
    int        want_stencil
) {
    if (!want_depth && !want_stencil) {
        return c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
    }
    c->gl.glGenRenderbuffers(1, out_rbo);
    if (*out_rbo == 0) {
        return 0;
    }
    c->gl.glBindRenderbuffer(WEBGL_GL_RENDERBUFFER, *out_rbo);

    WebGlEnum status = 0;
    if (want_depth && want_stencil) {
        if (samples > 0 && c->gl.glRenderbufferStorageMultisample) {
            c->gl.glRenderbufferStorageMultisample(
                WEBGL_GL_RENDERBUFFER, samples, WEBGL_GL_DEPTH24_STENCIL8, (WebGlSizei)w, (WebGlSizei)h
            );
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
            );
            return c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
        }
        if (use_es3) {
            c->gl.glRenderbufferStorage(
                WEBGL_GL_RENDERBUFFER, WEBGL_GL_DEPTH24_STENCIL8, (WebGlSizei)w, (WebGlSizei)h
            );
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
            );
            status = c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
            if (status == WEBGL_GL_FRAMEBUFFER_COMPLETE) {
                return status;
            }
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, 0
            );
        } else {
            c->gl.glRenderbufferStorage(
                WEBGL_GL_RENDERBUFFER, WEBGL_GL_DEPTH24_STENCIL8, (WebGlSizei)w, (WebGlSizei)h
            );
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
            );
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
            );
            status = c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
            if (status == WEBGL_GL_FRAMEBUFFER_COMPLETE) {
                drain_gl_errors(c);
                return status;
            }
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_ATTACHMENT, WEBGL_GL_RENDERBUFFER, 0
            );
            c->gl.glFramebufferRenderbuffer(
                WEBGL_GL_FRAMEBUFFER, WEBGL_GL_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, 0
            );
            drain_gl_errors(c);
        }
        c->gl.glRenderbufferStorage(
            WEBGL_GL_RENDERBUFFER, WEBGL_GL_DEPTH_COMPONENT16, (WebGlSizei)w, (WebGlSizei)h
        );
        c->gl.glFramebufferRenderbuffer(
            WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
        );
        return c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
    }
    if (want_depth) {
        WebGlEnum fmt = use_es3 ? WEBGL_GL_DEPTH_COMPONENT24 : WEBGL_GL_DEPTH_COMPONENT16;
        if (samples > 0 && c->gl.glRenderbufferStorageMultisample) {
            c->gl.glRenderbufferStorageMultisample(
                WEBGL_GL_RENDERBUFFER, samples, fmt, (WebGlSizei)w, (WebGlSizei)h
            );
        } else {
            c->gl.glRenderbufferStorage(WEBGL_GL_RENDERBUFFER, fmt, (WebGlSizei)w, (WebGlSizei)h);
        }
        c->gl.glFramebufferRenderbuffer(
            WEBGL_GL_FRAMEBUFFER, WEBGL_GL_DEPTH_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
        );
        status = c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
        if (status != WEBGL_GL_FRAMEBUFFER_COMPLETE && use_es3 && samples == 0) {
            c->gl.glRenderbufferStorage(
                WEBGL_GL_RENDERBUFFER, WEBGL_GL_DEPTH_COMPONENT16, (WebGlSizei)w, (WebGlSizei)h
            );
            status = c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
        }
        return status;
    }
    // Stencil only
    if (samples > 0 && c->gl.glRenderbufferStorageMultisample) {
        c->gl.glRenderbufferStorageMultisample(
            WEBGL_GL_RENDERBUFFER, samples, WEBGL_GL_STENCIL_INDEX8, (WebGlSizei)w, (WebGlSizei)h
        );
    } else {
        c->gl.glRenderbufferStorage(
            WEBGL_GL_RENDERBUFFER, WEBGL_GL_STENCIL_INDEX8, (WebGlSizei)w, (WebGlSizei)h
        );
    }
    c->gl.glFramebufferRenderbuffer(
        WEBGL_GL_FRAMEBUFFER, WEBGL_GL_STENCIL_ATTACHMENT, WEBGL_GL_RENDERBUFFER, *out_rbo
    );
    return c->gl.glCheckFramebufferStatus(WEBGL_GL_FRAMEBUFFER);
}

static void angle_try_create_msaa_fbo(
    BridgeCtx *c,
    uint32_t   w,
    uint32_t   h,
    int        want_depth,
    int        want_stencil
) {
    if (!c->gl.glRenderbufferStorageMultisample || !c->gl.glBlitFramebuffer) {
        return;
    }
    WebGlInt max_samples = 0;
    c->gl.glGetIntegerv(WEBGL_GL_MAX_SAMPLES, &max_samples);
    int32_t samples = max_samples >= 4 ? 4 : max_samples;
    if (samples < 2) {
        return;
    }
    c->gl.glGenFramebuffers(1, &c->default_msaa_fbo);
    c->gl.glGenRenderbuffers(1, &c->default_msaa_color_rbo);
    if (c->default_msaa_fbo == 0 || c->default_msaa_color_rbo == 0) {
        goto fail_msaa;
    }
    c->gl.glBindRenderbuffer(WEBGL_GL_RENDERBUFFER, c->default_msaa_color_rbo);
    c->gl.glRenderbufferStorageMultisample(
        WEBGL_GL_RENDERBUFFER, samples, WEBGL_GL_RGBA8, (WebGlSizei)w, (WebGlSizei)h
    );
    c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, c->default_msaa_fbo);
    c->gl.glFramebufferRenderbuffer(
        WEBGL_GL_FRAMEBUFFER, WEBGL_GL_COLOR_ATTACHMENT0, WEBGL_GL_RENDERBUFFER, c->default_msaa_color_rbo
    );
    WebGlEnum status = angle_attach_depth_stencil_rbo(
        c, &c->default_msaa_depth_rbo, w, h, 1, samples, want_depth, want_stencil
    );
    if (status == WEBGL_GL_FRAMEBUFFER_COMPLETE) {
        c->default_msaa_active = 1;
        c->default_msaa_samples = samples;
        return;
    }
fail_msaa:
    if (c->default_msaa_fbo != 0) {
        c->gl.glDeleteFramebuffers(1, &c->default_msaa_fbo);
        c->default_msaa_fbo = 0;
    }
    if (c->default_msaa_color_rbo != 0) {
        c->gl.glDeleteRenderbuffers(1, &c->default_msaa_color_rbo);
        c->default_msaa_color_rbo = 0;
    }
    if (c->default_msaa_depth_rbo != 0) {
        c->gl.glDeleteRenderbuffers(1, &c->default_msaa_depth_rbo);
        c->default_msaa_depth_rbo = 0;
    }
    c->default_msaa_active = 0;
    c->default_msaa_samples = 0;
    drain_gl_errors(c);
}

static void angle_clear_default_buffers_clean(BridgeCtx *c, int use_es3) {
    float init_a = (c->attr_flags & WEBGL_ATTR_ALPHA) ? 0.0f : 1.0f;
    WebGlBitfield mask = WEBGL_GL_COLOR_BUFFER_BIT;
    if (c->attr_flags & WEBGL_ATTR_DEPTH) {
        mask |= WEBGL_GL_DEPTH_BUFFER_BIT;
    }
    if (c->attr_flags & WEBGL_ATTR_STENCIL) {
        mask |= WEBGL_GL_STENCIL_BUFFER_BIT;
    }
    if (c->scissor_enabled) {
        c->gl.glDisable(WEBGL_GL_SCISSOR_TEST);
    }
    if (use_es3 && c->rasterizer_discard) {
        c->gl.glDisable(WEBGL_GL_RASTERIZER_DISCARD);
    }
    c->gl.glColorMask(1u, 1u, 1u, 1u);
    c->gl.glDepthMask(1u);
    c->gl.glStencilMask(0xFFFFFFFFu);
    c->gl.glClearColor(0.0f, 0.0f, 0.0f, init_a);
    c->gl.glClearDepthf(1.0f);
    c->gl.glClearStencil(0);

    c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, c->default_fbo);
    c->gl.glClear(mask);
    if (c->default_msaa_active && c->default_msaa_fbo != 0) {
        c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, c->default_msaa_fbo);
        c->gl.glClear(mask);
    }

    c->gl.glClearColor(c->clear_r, c->clear_g, c->clear_b, c->clear_a);
    c->gl.glClearDepthf(c->clear_depth);
    c->gl.glClearStencil(c->clear_stencil);
    c->gl.glColorMask(
        c->color_mask[0] ? 1u : 0u,
        c->color_mask[1] ? 1u : 0u,
        c->color_mask[2] ? 1u : 0u,
        c->color_mask[3] ? 1u : 0u
    );
    c->gl.glDepthMask(c->depth_mask ? 1u : 0u);
    c->gl.glStencilMaskSeparate(WEBGL_GL_FRONT, c->stencil_mask_front);
    c->gl.glStencilMaskSeparate(WEBGL_GL_BACK, c->stencil_mask_back);
    if (use_es3 && c->rasterizer_discard) {
        c->gl.glEnable(WEBGL_GL_RASTERIZER_DISCARD);
    }
    if (c->scissor_enabled) {
        c->gl.glEnable(WEBGL_GL_SCISSOR_TEST);
    }
}

static int angle_create_offscreen_fbo(BridgeCtx *c, uint32_t w, uint32_t h, int use_es3) {
    WebGlInt prev_tex = 0;
    WebGlInt prev_rbo = 0;
    WebGlInt prev_draw_fbo = 0;
    WebGlInt prev_read_fbo = 0;
    c->gl.glGetIntegerv(WEBGL_GL_TEXTURE_BINDING_2D, &prev_tex);
    c->gl.glGetIntegerv(WEBGL_GL_RENDERBUFFER_BINDING, &prev_rbo);
    c->gl.glGetIntegerv(WEBGL_GL_FRAMEBUFFER_BINDING, &prev_draw_fbo);
    if (use_es3) {
        c->gl.glGetIntegerv(WEBGL_GL_READ_FRAMEBUFFER_BINDING, &prev_read_fbo);
    } else {
        prev_read_fbo = prev_draw_fbo;
    }

    WebGlUint old_default_fbo = c->default_fbo;
    WebGlUint old_msaa_fbo = c->default_msaa_fbo;
    angle_delete_default_fbos(c);

    c->gl.glGenFramebuffers(1, &c->default_fbo);
    c->gl.glGenTextures(1, &c->default_color_tex);
    if (c->default_fbo == 0 || c->default_color_tex == 0) {
        angle_delete_default_fbos(c);
        c->gl.glBindTexture(WEBGL_GL_TEXTURE_2D, (WebGlUint)prev_tex);
        c->gl.glBindRenderbuffer(WEBGL_GL_RENDERBUFFER, (WebGlUint)prev_rbo);
        return 0;
    }

    c->gl.glBindTexture(WEBGL_GL_TEXTURE_2D, c->default_color_tex);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_MIN_FILTER, WEBGL_GL_NEAREST);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_MAG_FILTER, WEBGL_GL_NEAREST);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_WRAP_S, WEBGL_GL_CLAMP_TO_EDGE);
    c->gl.glTexParameteri(WEBGL_GL_TEXTURE_2D, WEBGL_GL_TEXTURE_WRAP_T, WEBGL_GL_CLAMP_TO_EDGE);
    int had_pbo = (use_es3 && c->bound_pixel_unpack_buf != 0) ? 1 : 0;
    if (had_pbo) {
        c->gl.glBindBuffer(WEBGL_GL_PIXEL_UNPACK_BUFFER, 0);
    }
    c->gl.glTexImage2D(
        WEBGL_GL_TEXTURE_2D,
        0,
        (WebGlInt)(use_es3 ? WEBGL_GL_RGBA8 : WEBGL_GL_RGBA),
        (WebGlSizei)w,
        (WebGlSizei)h,
        0,
        WEBGL_GL_RGBA,
        WEBGL_GL_UNSIGNED_BYTE,
        NULL
    );
    if (had_pbo) {
        c->gl.glBindBuffer(WEBGL_GL_PIXEL_UNPACK_BUFFER, c->bound_pixel_unpack_buf);
    }

    c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, c->default_fbo);
    c->gl.glFramebufferTexture2D(
        WEBGL_GL_FRAMEBUFFER,
        WEBGL_GL_COLOR_ATTACHMENT0,
        WEBGL_GL_TEXTURE_2D,
        c->default_color_tex,
        0
    );

    int want_depth = (c->attr_flags & WEBGL_ATTR_DEPTH) != 0 ? 1 : 0;
    int want_stencil = (c->attr_flags & WEBGL_ATTR_STENCIL) != 0 ? 1 : 0;
    int want_aa = (c->attr_flags & WEBGL_ATTR_ANTIALIAS) != 0 ? 1 : 0;

    WebGlEnum status = angle_attach_depth_stencil_rbo(
        c, &c->default_depth_rbo, w, h, use_es3, 0, want_depth, want_stencil
    );
    if (status == WEBGL_GL_FRAMEBUFFER_COMPLETE && want_aa && use_es3) {
        angle_try_create_msaa_fbo(c, w, h, want_depth, want_stencil);
    }

    if (status == WEBGL_GL_FRAMEBUFFER_COMPLETE) {
        angle_clear_default_buffers_clean(c, use_es3);
    }

    c->gl.glViewport(0, 0, (WebGlSizei)w, (WebGlSizei)h);
    c->gl.glScissor(0, 0, (WebGlSizei)w, (WebGlSizei)h);

    // Restore caller's previously bound texture, renderbuffer, and framebuffer(s).
    c->gl.glBindTexture(WEBGL_GL_TEXTURE_2D, (WebGlUint)prev_tex);
    c->gl.glBindRenderbuffer(WEBGL_GL_RENDERBUFFER, (WebGlUint)prev_rbo);

    int draw_was_def = ((WebGlUint)prev_draw_fbo == 0u ||
                        (WebGlUint)prev_draw_fbo == old_default_fbo ||
                        (old_msaa_fbo != 0u && (WebGlUint)prev_draw_fbo == old_msaa_fbo));
    int read_was_def = ((WebGlUint)prev_read_fbo == 0u ||
                        (WebGlUint)prev_read_fbo == old_default_fbo ||
                        (old_msaa_fbo != 0u && (WebGlUint)prev_read_fbo == old_msaa_fbo));
    WebGlUint restore_draw = draw_was_def ? webgl_internal_default_draw_fbo(c) : (WebGlUint)prev_draw_fbo;
    WebGlUint restore_read = read_was_def ? webgl_internal_default_read_fbo(c) : (WebGlUint)prev_read_fbo;
    if (use_es3 && restore_draw != restore_read) {
        c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, restore_draw);
        c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, restore_read);
    } else {
        c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, restore_draw);
    }
    return status == WEBGL_GL_FRAMEBUFFER_COMPLETE ? 1 : 0;
}

static int angle_display_shared_by_other_ctx(const BridgeCtx *c) {
    if (!c || c->egl_dpy == WEBGL_EGL_NO_DISPLAY) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_CONTEXTS; i++) {
        const BridgeCtx *other = &g_ctxs[i];
        if (other != c && other->active &&
            webgl_internal_is_angle_ctx(other) &&
            other->egl_dpy == c->egl_dpy) {
            return 1;
        }
    }
    return 0;
}

static void angle_teardown(BridgeCtx *c) {
    int dpy_shared = angle_display_shared_by_other_ctx(c);
    if (c->egl_dpy != WEBGL_EGL_NO_DISPLAY && c->egl.eglMakeCurrent) {
        if (c->egl_ctx != WEBGL_EGL_NO_CONTEXT && c->egl_surf != WEBGL_EGL_NO_SURFACE) {
            c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx);
            if (c->sw_syncs && c->gl.glDeleteSync) {
                for (uint32_t i = 0; i < WEBGL_MAX_SW_SYNCS; i++) {
                    if (c->sw_syncs[i].active && c->sw_syncs[i].native_sync) {
                        c->gl.glDeleteSync(c->sw_syncs[i].native_sync);
                        c->sw_syncs[i].native_sync = NULL;
                    }
                }
            }
            if (c->gl.glDeleteFramebuffers && c->gl.glDeleteTextures && c->gl.glDeleteRenderbuffers) {
                angle_delete_default_fbos(c);
            }
        }
        c->egl.eglMakeCurrent(c->egl_dpy, WEBGL_EGL_NO_SURFACE, WEBGL_EGL_NO_SURFACE, WEBGL_EGL_NO_CONTEXT);
        g_current_angle_handle = 0;
    }
    if (c->egl_ctx != WEBGL_EGL_NO_CONTEXT && c->egl.eglDestroyContext) {
        c->egl.eglDestroyContext(c->egl_dpy, c->egl_ctx);
    }
    if (c->egl_surf != WEBGL_EGL_NO_SURFACE && c->egl.eglDestroySurface) {
        c->egl.eglDestroySurface(c->egl_dpy, c->egl_surf);
    }
    if (!dpy_shared && c->egl_dpy != WEBGL_EGL_NO_DISPLAY && c->egl.eglTerminate) {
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
    c->default_msaa_fbo = 0;
    c->default_msaa_color_rbo = 0;
    c->default_msaa_depth_rbo = 0;
    c->default_msaa_active = 0;
    c->default_msaa_samples = 0;
}

static WebGlEglDisplay angle_open_display(const WebGlEglApi *egl, int32_t platform) {
    if (platform != WEBGL_PLATFORM_AUTO && egl->eglQueryString && egl->eglGetPlatformDisplayEXT) {
        const char *client_exts = egl->eglQueryString(WEBGL_EGL_NO_DISPLAY, WEBGL_EGL_EXTENSIONS);
        if (egl_has_extension(client_exts, "EGL_EXT_platform_base") &&
            egl_has_extension(client_exts, "EGL_ANGLE_platform_angle")) {
            WebGlEglInt attribs[8];
            int n = 0;
            if (platform == WEBGL_PLATFORM_D3D11) {
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_D3D11_ANGLE;
            } else if (platform == WEBGL_PLATFORM_VULKAN) {
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_VULKAN_ANGLE;
            } else if (platform == WEBGL_PLATFORM_METAL) {
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_METAL_ANGLE;
            } else if (platform == WEBGL_PLATFORM_OPENGL) {
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_OPENGL_ANGLE;
            } else if (platform == WEBGL_PLATFORM_SWIFTSHADER) {
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_TYPE_VULKAN_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_DEVICE_TYPE_ANGLE;
                attribs[n++] = WEBGL_EGL_PLATFORM_ANGLE_DEVICE_TYPE_SWIFTSHADER_ANGLE;
            }
            if (n > 0) {
                attribs[n++] = WEBGL_EGL_NONE;
                WebGlEglDisplay pdpy = egl->eglGetPlatformDisplayEXT(
                    WEBGL_EGL_PLATFORM_ANGLE_ANGLE,
                    (void *)WEBGL_EGL_DEFAULT_DISPLAY,
                    attribs
                );
                if (pdpy != WEBGL_EGL_NO_DISPLAY) {
                    WebGlEglInt maj = 0, min = 0;
                    if (egl->eglInitialize(pdpy, &maj, &min) == WEBGL_EGL_TRUE) {
                        return pdpy;
                    }
                }
            }
        }
    }
    WebGlEglDisplay dpy = egl->eglGetDisplay(WEBGL_EGL_DEFAULT_DISPLAY);
    if (dpy == WEBGL_EGL_NO_DISPLAY) {
        return WEBGL_EGL_NO_DISPLAY;
    }
    WebGlEglInt major = 0, minor = 0;
    if (egl->eglInitialize(dpy, &major, &minor) != WEBGL_EGL_TRUE) {
        return WEBGL_EGL_NO_DISPLAY;
    }
    return dpy;
}

static WebGlEglContext angle_create_hardened_context(
    BridgeCtx      *c,
    WebGlEglConfig  cfg,
    int             client_ver,
    const char     *dpy_exts
) {
    int has_robust_init = egl_has_extension(dpy_exts, "EGL_ANGLE_robust_resource_initialization");
    int has_webgl_compat = egl_has_extension(dpy_exts, "EGL_ANGLE_create_context_webgl_compatibility");
    int has_robust_access = egl_has_extension(dpy_exts, "EGL_EXT_create_context_robustness");

    if (has_robust_init || has_webgl_compat || has_robust_access) {
        WebGlEglInt attribs[12];
        int n = 0;
        attribs[n++] = WEBGL_EGL_CONTEXT_CLIENT_VERSION;
        attribs[n++] = client_ver;
        if (has_robust_init) {
            attribs[n++] = WEBGL_EGL_ROBUST_RESOURCE_INITIALIZATION_ANGLE;
            attribs[n++] = (WebGlEglInt)WEBGL_EGL_TRUE;
        }
        if (has_webgl_compat) {
            attribs[n++] = WEBGL_EGL_CONTEXT_WEBGL_COMPATIBILITY_ANGLE;
            attribs[n++] = (WebGlEglInt)WEBGL_EGL_TRUE;
        }
        if (has_robust_access) {
            attribs[n++] = WEBGL_EGL_CONTEXT_OPENGL_ROBUST_ACCESS_EXT;
            attribs[n++] = (WebGlEglInt)WEBGL_EGL_TRUE;
        }
        attribs[n++] = WEBGL_EGL_NONE;
        WebGlEglContext ctx = c->egl.eglCreateContext(c->egl_dpy, cfg, WEBGL_EGL_NO_CONTEXT, attribs);
        if (ctx != WEBGL_EGL_NO_CONTEXT) {
            c->angle_robust_init = has_robust_init;
            c->angle_webgl_compat = has_webgl_compat;
            c->angle_robust_access = has_robust_access;
            return ctx;
        }
    }
    c->angle_robust_init = 0;
    c->angle_webgl_compat = 0;
    c->angle_robust_access = 0;
    const WebGlEglInt plain[] = {WEBGL_EGL_CONTEXT_CLIENT_VERSION, client_ver, WEBGL_EGL_NONE};
    return c->egl.eglCreateContext(c->egl_dpy, cfg, WEBGL_EGL_NO_CONTEXT, plain);
}

static int try_init_angle(BridgeCtx *c, uint32_t w, uint32_t h, const char *lib_dir) {
    if (!open_angle_pair(lib_dir, &c->egl_lib, &c->gles_lib)) {
        return 0;
    }
    if (!load_egl_symbols(c->egl_lib, &c->egl)) {
        angle_teardown(c);
        return 0;
    }
    c->egl_dpy = angle_open_display(&c->egl, c->requested_platform);
    if (c->egl_dpy == WEBGL_EGL_NO_DISPLAY) {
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
    int want_es3 = (c->webgl_version != 1u);
    if (want_es3 && c->egl.eglChooseConfig(c->egl_dpy, cfg_es3, &cfg, 1, &num_cfg) == WEBGL_EGL_TRUE && num_cfg > 0) {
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

    const char *dpy_exts = c->egl.eglQueryString
        ? c->egl.eglQueryString(c->egl_dpy, WEBGL_EGL_EXTENSIONS)
        : NULL;

    if (es3) {
        c->egl_ctx = angle_create_hardened_context(c, cfg, 3, dpy_exts);
    }
    if (c->egl_ctx == WEBGL_EGL_NO_CONTEXT) {
        es3 = 0;
        c->egl_ctx = angle_create_hardened_context(c, cfg, 2, dpy_exts);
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
    if (!es3 && c->angle_webgl_compat && c->gl.glRequestExtensionANGLE) {
        c->gl.glRequestExtensionANGLE("GL_OES_packed_depth_stencil");
        drain_gl_errors(c);
    }
    if (!angle_create_offscreen_fbo(c, w, h, es3)) {
        angle_teardown(c);
        return 0;
    }
    c->backend_kind = es3 ? WEBGL_ACTIVE_ANGLE_GLES3 : WEBGL_ACTIVE_ANGLE_GLES2;
    return 1;
}

static void sw_init_backbuffer_alpha(BridgeCtx *c) {
    if (!c || !c->sw_rgba || c->sw_rgba_bytes == 0) {
        return;
    }
    if ((c->attr_flags & WEBGL_ATTR_ALPHA) == 0) {
        for (size_t i = 3; i < c->sw_rgba_bytes; i += 4) {
            c->sw_rgba[i] = 255u;
        }
    }
}

// ============================================================================
// Exported C11 bridge API
// ============================================================================

int32_t webgl_bridge_probe_angle(WebGlBytesRo lib_dir) {
    char dir_buf[WEBGL_MAX_PATH_BYTES];
    dir_buf[0] = '\0';
    if (lib_dir.len > 0 && !webgl_internal_copy_cstr_bounded(lib_dir, dir_buf, sizeof(dir_buf))) {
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

uint32_t webgl_bridge_create_context_ex(
    uint32_t     width,
    uint32_t     height,
    int32_t      requested_backend,
    WebGlBytesRo lib_dir,
    uint32_t     attr_flags,
    int32_t      platform,
    uint64_t     max_vram_bytes,
    int32_t     *out_active_backend
) {
    if (out_active_backend) {
        *out_active_backend = WEBGL_ACTIVE_NONE;
    }
    size_t fb_bytes = 0;
    if (!webgl_internal_calc_rgba_bytes(width, height, &fb_bytes)) {
        return 0;
    }
    char dir_buf[WEBGL_MAX_PATH_BYTES];
    dir_buf[0] = '\0';
    if (lib_dir.len > 0 && !webgl_internal_copy_cstr_bounded(lib_dir, dir_buf, sizeof(dir_buf))) {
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
    c->attr_flags = attr_flags;
    c->webgl_version = (attr_flags & WEBGL_ATTR_VERSION_1) ? 1u : 2u;
    c->requested_platform = platform;
    c->max_vram_bytes = max_vram_bytes > 0 ? max_vram_bytes : (uint64_t)WEBGL_MAX_FB_BYTES;
    c->viewport_w = (int32_t)width;
    c->viewport_h = (int32_t)height;
    c->scissor_w = (int32_t)width;
    c->scissor_h = (int32_t)height;
    c->clear_depth = 1.0f;
    c->color_mask[0] = 1;
    c->color_mask[1] = 1;
    c->color_mask[2] = 1;
    c->color_mask[3] = 1;
    c->depth_mask = 1;
    c->stencil_mask_front = 0xFFFFFFFFu;
    c->stencil_mask_back = 0xFFFFFFFFu;
    c->pack_alignment = 4;
    c->unpack_alignment = 4;
    c->next_sw_id = 1u;

    int angle_ok = 0;
    if (requested_backend == WEBGL_REQ_AUTO_ANGLE) {
        angle_ok = try_init_angle(c, width, height, dir_buf);
    }

    if (!angle_ok) {
        c->sw_rgba = (uint8_t *)calloc(1, fb_bytes);
        if (!c->sw_rgba || !sw_init_tables(c, 1)) {
            sw_teardown(c);
            memset(c, 0, sizeof(*c));
            return 0;
        }
        c->sw_rgba_bytes = fb_bytes;
        sw_init_backbuffer_alpha(c);
        c->backend_kind = WEBGL_ACTIVE_SOFTWARE_NULL;
    } else if (!sw_init_tables(c, 0)) {
        angle_teardown(c);
        sw_teardown(c);
        memset(c, 0, sizeof(*c));
        return 0;
    }

    g_ctx_gen[slot_idx] = (g_ctx_gen[slot_idx] + 1u) & 0x00FFFFFFu;
    if (g_ctx_gen[slot_idx] == 0) {
        g_ctx_gen[slot_idx] = 1u;
    }
    c->generation = g_ctx_gen[slot_idx];
    c->active = 1;
    uint32_t out_handle = (c->generation << 8) | (slot_idx + 1u);
    if (webgl_internal_is_angle_ctx(c)) {
        g_current_angle_handle = out_handle;
    }

    if (out_active_backend) {
        *out_active_backend = c->backend_kind;
    }
    return out_handle;
}

uint32_t webgl_bridge_create_context(
    uint32_t     width,
    uint32_t     height,
    int32_t      requested_backend,
    WebGlBytesRo lib_dir,
    int32_t     *out_active_backend
) {
    uint32_t default_flags = WEBGL_ATTR_ALPHA | WEBGL_ATTR_DEPTH |
                             WEBGL_ATTR_STENCIL | WEBGL_ATTR_PREMULTIPLIED_ALPHA;
    return webgl_bridge_create_context_ex(
        width,
        height,
        requested_backend,
        lib_dir,
        default_flags,
        WEBGL_PLATFORM_AUTO,
        (uint64_t)WEBGL_MAX_FB_BYTES,
        out_active_backend
    );
}

void webgl_bridge_destroy_context(uint32_t handle) {
    BridgeCtx *c = lookup_ctx_raw(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        angle_teardown(c);
    }
    sw_teardown(c);
    memset(c, 0, sizeof(*c));
}

int32_t webgl_bridge_get_max_color_attachments(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 1;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) {
        return 1;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) {
        WebGlInt val = 8;
        c->gl.glGetIntegerv(WEBGL_GL_MAX_COLOR_ATTACHMENTS, &val);
        if (val < 1) {
            return 1;
        }
        return val > 16 ? 16 : val;
    }
    return 8;
}

int32_t webgl_bridge_resize(uint32_t handle, uint32_t width, uint32_t height) {
    BridgeCtx *c = lookup_ctx_raw(handle);
    if (!c) {
        return 0;
    }
    size_t fb_bytes = 0;
    if (!webgl_internal_calc_rgba_bytes(width, height, &fb_bytes)) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) != WEBGL_EGL_TRUE) {
            return 0;
        }
        g_current_angle_handle = handle;
        int use_es3 = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) ? 1 : 0;
        if (!angle_create_offscreen_fbo(c, width, height, use_es3)) {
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
        sw_init_backbuffer_alpha(c);
    }
    c->width = width;
    c->height = height;
    c->viewport_x = 0;
    c->viewport_y = 0;
    c->viewport_w = (int32_t)width;
    c->viewport_h = (int32_t)height;
    c->scissor_x = 0;
    c->scissor_y = 0;
    c->scissor_w = (int32_t)width;
    c->scissor_h = (int32_t)height;
    return 1;
}

int32_t webgl_bridge_make_current(uint32_t handle) {
    BridgeCtx *c = lookup_ctx_raw(handle);
    if (!c) {
        return 0;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return 1;
    }
    if (c->egl.eglMakeCurrent(c->egl_dpy, c->egl_surf, c->egl_surf, c->egl_ctx) != WEBGL_EGL_TRUE) {
        return 0;
    }
    g_current_angle_handle = handle;
    return 1;
}

uint32_t webgl_bridge_get_error(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return WEBGL_GL_NO_ERROR;
    }
    return c->gl.glGetError();
}

void webgl_bridge_end_frame(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || (c->attr_flags & WEBGL_ATTR_PRESERVE_DRAWING_BUFFER) != 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        int use_es3 = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) ? 1 : 0;
        WebGlInt prev_draw_fbo = 0;
        WebGlInt prev_read_fbo = 0;
        c->gl.glGetIntegerv(WEBGL_GL_FRAMEBUFFER_BINDING, &prev_draw_fbo);
        if (use_es3) {
            c->gl.glGetIntegerv(WEBGL_GL_READ_FRAMEBUFFER_BINDING, &prev_read_fbo);
        } else {
            prev_read_fbo = prev_draw_fbo;
        }
        angle_clear_default_buffers_clean(c, use_es3);
        if (use_es3 && prev_draw_fbo != prev_read_fbo) {
            c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, (WebGlUint)prev_draw_fbo);
            c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, (WebGlUint)prev_read_fbo);
        } else {
            c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, (WebGlUint)prev_draw_fbo);
        }
        return;
    }
    if (c->sw_rgba && c->sw_rgba_bytes > 0) {
        memset(c->sw_rgba, 0, c->sw_rgba_bytes);
        sw_init_backbuffer_alpha(c);
    }
}

void webgl_bridge_set_unpack_flags(uint32_t handle, int32_t flip_y, int32_t premultiply_alpha) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->unpack_flip_y = flip_y ? 1 : 0;
    c->unpack_premultiply_alpha = premultiply_alpha ? 1 : 0;
}

// ---- Buffers ---------------------------------------------------------------

uint32_t webgl_bridge_create_buffer(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenBuffers(1, &id);
        return id;
    }
    if (!c->sw_buffers) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_BUFFERS; i++) {
        if (!c->sw_buffers[i].active) {
            memset(&c->sw_buffers[i], 0, sizeof(c->sw_buffers[i]));
            c->sw_buffers[i].active = 1;
            c->sw_buffers[i].id = c->next_sw_id++;
            return c->sw_buffers[i].id;
        }
    }
    return 0;
}

void webgl_bridge_delete_buffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_array_buf == id) { c->bound_array_buf = 0; }
    if (c->bound_vao == 0 && c->bound_element_buf == id) { c->bound_element_buf = 0; }
    if (c->bound_uniform_buf == id) { c->bound_uniform_buf = 0; }
    if (c->bound_copy_read_buf == id) { c->bound_copy_read_buf = 0; }
    if (c->bound_copy_write_buf == id) { c->bound_copy_write_buf = 0; }
    if (c->bound_pixel_pack_buf == id) { c->bound_pixel_pack_buf = 0; }
    if (c->bound_pixel_unpack_buf == id) { c->bound_pixel_unpack_buf = 0; }
    if (c->bound_tfb_buf == id) { c->bound_tfb_buf = 0; }
    if (c->bound_vao != 0 && c->sw_vaos) {
        SwVao *cur_vao = webgl_internal_sw_find_vao(c, c->bound_vao);
        if (cur_vao && cur_vao->ebo_id == id) {
            cur_vao->ebo_id = 0;
        }
    }
    SwBuffer *buf = webgl_internal_sw_find_buffer(c, id);
    if (buf) {
        free(buf->data);
        memset(buf, 0, sizeof(*buf));
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint bid = id;
        c->gl.glDeleteBuffers(1, &bid);
    }
}

void webgl_bridge_bind_buffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (target == WEBGL_GL_ARRAY_BUFFER) {
        c->bound_array_buf = id;
    } else if (target == WEBGL_GL_ELEMENT_ARRAY_BUFFER) {
        if (c->bound_vao != 0 && c->sw_vaos) {
            SwVao *v = sw_ensure_shadow_vao(c, c->bound_vao);
            if (v) { v->ebo_id = id; }
        } else {
            c->bound_element_buf = id;
        }
        if (id != 0 && webgl_internal_is_angle_ctx(c)) {
            (void)sw_ensure_shadow_buffer(c, id);
        }
    } else if (target == WEBGL_GL_UNIFORM_BUFFER) {
        c->bound_uniform_buf = id;
    } else if (target == WEBGL_GL_COPY_READ_BUFFER) {
        c->bound_copy_read_buf = id;
    } else if (target == WEBGL_GL_COPY_WRITE_BUFFER) {
        c->bound_copy_write_buf = id;
    } else if (target == WEBGL_GL_PIXEL_PACK_BUFFER) {
        c->bound_pixel_pack_buf = id;
    } else if (target == WEBGL_GL_PIXEL_UNPACK_BUFFER) {
        c->bound_pixel_unpack_buf = id;
    } else if (target == WEBGL_GL_TRANSFORM_FEEDBACK_BUFFER) {
        c->bound_tfb_buf = id;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glBindBuffer(target, id);
    }
}

static void angle_zero_buffer_data(BridgeCtx *c, uint32_t target, uint64_t byte_len, uint32_t usage) {
    if (byte_len == 0) {
        c->gl.glBufferData(target, 0, NULL, usage);
        return;
    }
    if (byte_len <= 1048576u) {
        uint8_t *zeros = (uint8_t *)calloc(1, (size_t)byte_len);
        if (zeros) {
            c->gl.glBufferData(target, (WebGlSizeiptr)byte_len, zeros, usage);
            free(zeros);
            return;
        }
    }
    c->gl.glBufferData(target, (WebGlSizeiptr)byte_len, NULL, usage);
    static const uint8_t kZeroChunk[65536] = {0};
    uint64_t off = 0;
    while (off < byte_len) {
        uint64_t rem = byte_len - off;
        uint64_t chunk = rem > sizeof(kZeroChunk) ? sizeof(kZeroChunk) : rem;
        c->gl.glBufferSubData(target, (WebGlIntptr)off, (WebGlSizeiptr)chunk, kZeroChunk);
        off += chunk;
    }
}

static void sw_store_buffer_data(SwBuffer *buf, uint64_t byte_len, WebGlBytesRo data, uint32_t usage) {
    if (!buf) {
        return;
    }
    uint8_t *mem = NULL;
    if (byte_len > 0) {
        mem = (uint8_t *)calloc(1, (size_t)byte_len);
        if (!mem) {
            return;
        }
        if (data.len > 0) {
            memcpy(mem, data.data, (size_t)byte_len);
        }
    }
    free(buf->data);
    buf->data = mem;
    buf->byte_len = (size_t)byte_len;
    buf->usage = usage;
}

void webgl_bridge_buffer_data(
    uint32_t     handle,
    uint32_t     target,
    uint64_t     byte_len,
    WebGlBytesRo data,
    uint32_t     usage
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (byte_len > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    if (data.len > 0 && (uint64_t)data.len < byte_len) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (data.len > 0) {
            c->gl.glBufferData(target, (WebGlSizeiptr)byte_len, data.data, usage);
        } else {
            angle_zero_buffer_data(c, target, byte_len, usage);
        }
        if (target == WEBGL_GL_ELEMENT_ARRAY_BUFFER && byte_len <= c->max_vram_bytes) {
            uint32_t ebo_id = sw_current_ebo_id(c);
            SwBuffer *shadow = sw_ensure_shadow_buffer(c, ebo_id);
            sw_store_buffer_data(shadow, byte_len, data, usage);
        }
        return;
    }
    SwBuffer *buf = webgl_internal_sw_bound_buffer(c, target);
    sw_store_buffer_data(buf, byte_len, data, usage);
}

void webgl_bridge_buffer_sub_data(uint32_t handle, uint32_t target, uint64_t offset, WebGlBytesRo data) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(data)) {
        return;
    }
    if (offset > (uint64_t)PTRDIFF_MAX || (uint64_t)data.len > (uint64_t)PTRDIFF_MAX) {
        return;
    }
    if (data.len == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glBufferSubData(target, (WebGlIntptr)offset, (WebGlSizeiptr)data.len, data.data);
        if (target == WEBGL_GL_ELEMENT_ARRAY_BUFFER) {
            SwBuffer *shadow = webgl_internal_sw_bound_buffer(c, WEBGL_GL_ELEMENT_ARRAY_BUFFER);
            if (shadow && shadow->data && offset <= (uint64_t)shadow->byte_len &&
                (uint64_t)data.len <= (uint64_t)shadow->byte_len - offset) {
                memcpy(shadow->data + (size_t)offset, data.data, (size_t)data.len);
            }
        }
        return;
    }
    SwBuffer *buf = webgl_internal_sw_bound_buffer(c, target);
    if (!buf || !buf->data) {
        return;
    }
    if (offset <= (uint64_t)buf->byte_len && (uint64_t)data.len <= (uint64_t)buf->byte_len - offset) {
        memcpy(buf->data + (size_t)offset, data.data, (size_t)data.len);
    }
}

// Defense(ebo_shadow_bounds): checks element alignment and req <= byte_len -
// offset against the CPU shadow EBO before scanning vertex indices and skips
// fixed primitive-restart sentinels (0xFF/0xFFFF/0xFFFFFFFF).
// Cost: unvalidated indexed draws read out-of-bounds VBO memory on GPU drivers.
int32_t webgl_bridge_ebo_max_index(
    uint32_t  handle,
    uint32_t  native_ebo_id,
    int32_t   count,
    uint32_t  index_type,
    uint64_t  offset,
    int32_t   primitive_restart,
    uint32_t *out_max_index
) {
    if (out_max_index) {
        *out_max_index = 0u;
    }
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || native_ebo_id == 0 || count < 0) {
        return -1;
    }
    size_t elem_sz = 0u;
    if (index_type == WEBGL_GL_UNSIGNED_BYTE) {
        elem_sz = 1u;
    } else if (index_type == WEBGL_GL_UNSIGNED_SHORT) {
        elem_sz = 2u;
    } else if (index_type == WEBGL_GL_UNSIGNED_INT) {
        elem_sz = 4u;
    } else {
        return -1;
    }
    if ((offset % (uint64_t)elem_sz) != 0u) {
        return -1;
    }
    if (count == 0) {
        return 0;
    }
    SwBuffer *buf = webgl_internal_sw_find_buffer(c, native_ebo_id);
    if (!buf) {
        return -1;
    }
    uint64_t req = (uint64_t)(uint32_t)count * (uint64_t)elem_sz;
    if (offset > (uint64_t)buf->byte_len || req > (uint64_t)buf->byte_len - offset) {
        return -1;
    }
    if (!buf->data) {
        return -1;
    }

    const uint8_t *base = buf->data + (size_t)offset;
    uint32_t max_v = 0u;
    int has_any = 0;
    uint32_t n = (uint32_t)count;
    if (elem_sz == 1u) {
        for (uint32_t i = 0; i < n; i++) {
            uint8_t v = base[i];
            if (primitive_restart && v == 0xFFu) {
                continue;
            }
            if (!has_any || (uint32_t)v > max_v) {
                max_v = (uint32_t)v;
                has_any = 1;
            }
        }
    } else if (elem_sz == 2u) {
        for (uint32_t i = 0; i < n; i++) {
            uint16_t v = 0u;
            memcpy(&v, base + (size_t)i * 2u, 2u);
            if (primitive_restart && v == 0xFFFFu) {
                continue;
            }
            if (!has_any || (uint32_t)v > max_v) {
                max_v = (uint32_t)v;
                has_any = 1;
            }
        }
    } else {
        for (uint32_t i = 0; i < n; i++) {
            uint32_t v = 0u;
            memcpy(&v, base + (size_t)i * 4u, 4u);
            if (primitive_restart && v == 0xFFFFFFFFu) {
                continue;
            }
            if (!has_any || v > max_v) {
                max_v = v;
                has_any = 1;
            }
        }
    }
    if (out_max_index) {
        *out_max_index = max_v;
    }
    return has_any ? 1 : 0;
}

// ---- Shaders & Programs ----------------------------------------------------

uint32_t webgl_bridge_create_shader(uint32_t handle, uint32_t shader_type) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        return c->gl.glCreateShader(shader_type);
    }
    if (!c->sw_shaders) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SHADERS; i++) {
        if (!c->sw_shaders[i].active) {
            memset(&c->sw_shaders[i], 0, sizeof(c->sw_shaders[i]));
            c->sw_shaders[i].active = 1;
            c->sw_shaders[i].id = c->next_sw_id++;
            c->sw_shaders[i].shader_type = shader_type;
            return c->sw_shaders[i].id;
        }
    }
    return 0;
}

void webgl_bridge_delete_shader(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glDeleteShader(id);
        return;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, id);
    if (sh) {
        free(sh->source);
        memset(sh, 0, sizeof(*sh));
    }
}

void webgl_bridge_shader_source(uint32_t handle, uint32_t id, WebGlBytesRo src) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0 || !webgl_internal_bytes_ro_valid(src)) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        const char *ptr = src.len > 0 ? (const char *)src.data : "";
        WebGlInt len = (WebGlInt)src.len;
        c->gl.glShaderSource(id, 1, &ptr, &len);
        return;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, id);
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glCompileShader(id);
        WebGlInt ok = 0;
        c->gl.glGetShaderiv(id, WEBGL_GL_COMPILE_STATUS, &ok);
        return ok != 0 ? 1 : 0;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, id);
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0 || !webgl_internal_bytes_rw_valid(dst)) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (dst.len == 0) {
            return 0;
        }
        WebGlSizei out_len = 0;
        c->gl.glGetShaderInfoLog(id, (WebGlSizei)dst.len, &out_len, (char *)dst.data);
        return out_len > 0 ? out_len : 0;
    }
    SwShader *sh = webgl_internal_sw_find_shader(c, id);
    if (!sh) {
        return 0;
    }
    return webgl_internal_copy_str_to_slice(sh->info_log, dst);
}

uint32_t webgl_bridge_create_program(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        return c->gl.glCreateProgram();
    }
    if (!c->sw_programs) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_PROGRAMS; i++) {
        if (!c->sw_programs[i].active) {
            memset(&c->sw_programs[i], 0, sizeof(c->sw_programs[i]));
            c->sw_programs[i].active = 1;
            c->sw_programs[i].id = c->next_sw_id++;
            return c->sw_programs[i].id;
        }
    }
    return 0;
}

void webgl_bridge_delete_program(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_program == id) {
        c->bound_program = 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glDeleteProgram(id);
        return;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, id);
    if (pr) {
        memset(pr, 0, sizeof(*pr));
    }
}

void webgl_bridge_attach_shader(uint32_t handle, uint32_t prog_id, uint32_t shader_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || shader_id == 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glAttachShader(prog_id, shader_id);
        return;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    SwShader *sh = webgl_internal_sw_find_shader(c, shader_id);
    if (!pr || !sh) {
        return;
    }
    if (sh->shader_type == WEBGL_GL_VERTEX_SHADER) {
        pr->vs_id = shader_id;
    } else if (sh->shader_type == WEBGL_GL_FRAGMENT_SHADER) {
        pr->fs_id = shader_id;
    }
}

static int sw_is_ws(char ch) {
    return ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n';
}

static int sw_is_sampler_type_tok(const char *tok, size_t len) {
    static const char *const kSamplers[] = {
        "sampler2D", "sampler3D", "samplerCube", "sampler2DShadow",
        "sampler2DArray", "sampler2DArrayShadow", "samplerCubeShadow",
        "isampler2D", "isampler3D", "isamplerCube", "isampler2DArray",
        "usampler2D", "usampler3D", "usamplerCube", "usampler2DArray"
    };
    for (size_t i = 0; i < sizeof(kSamplers) / sizeof(kSamplers[0]); i++) {
        size_t sl = strlen(kSamplers[i]);
        if (len == sl && memcmp(tok, kSamplers[i], sl) == 0) {
            return 1;
        }
    }
    return 0;
}

static int sw_is_prec_tok(const char *tok, size_t len) {
    return (len == 4 && memcmp(tok, "lowp", 4) == 0) ||
           (len == 7 && memcmp(tok, "mediump", 7) == 0) ||
           (len == 5 && memcmp(tok, "highp", 5) == 0);
}

static void sw_collect_shader_samplers(SwProgram *pr, const char *s, size_t n) {
    if (!pr || !s || n == 0) {
        return;
    }
    int depth = 0;
    size_t p = 0;
    while (p < n) {
        if (s[p] == '{') { depth++; p++; continue; }
        if (s[p] == '}') { if (depth > 0) { depth--; } p++; continue; }
        if (depth > 0 || !is_ident_char(s[p])) { p++; continue; }
        size_t ks = p;
        while (p < n && is_ident_char(s[p])) { p++; }
        if (p - ks != 7 || memcmp(s + ks, "uniform", 7) != 0) {
            continue;
        }
        while (p < n && sw_is_ws(s[p])) { p++; }
        size_t ts = p;
        while (p < n && is_ident_char(s[p])) { p++; }
        if (sw_is_prec_tok(s + ts, p - ts)) {
            while (p < n && sw_is_ws(s[p])) { p++; }
            ts = p;
            while (p < n && is_ident_char(s[p])) { p++; }
        }
        if (!sw_is_sampler_type_tok(s + ts, p - ts)) {
            continue;
        }
        while (p < n && sw_is_ws(s[p])) { p++; }
        size_t ns = p;
        while (p < n && is_ident_char(s[p])) { p++; }
        if (p > ns) {
            int32_t loc = webgl_internal_sw_hash_location(s + ns, p - ns);
            int dup = 0;
            for (uint32_t i = 0; i < pr->sampler_count; i++) {
                if (pr->sampler_locs[i] == loc) {
                    dup = 1;
                    break;
                }
            }
            if (!dup && pr->sampler_count < 32u) {
                uint32_t idx = pr->sampler_count++;
                pr->sampler_locs[idx] = loc;
                pr->sampler_units[idx] = 0;
            }
        }
    }
}

int32_t webgl_bridge_link_program(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glLinkProgram(prog_id);
        WebGlInt ok = 0;
        c->gl.glGetProgramiv(prog_id, WEBGL_GL_LINK_STATUS, &ok);
        return ok != 0 ? 1 : 0;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    pr->linked = 1;
    pr->sampler_count = 0u;
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    SwShader *fs = webgl_internal_sw_find_shader(c, pr->fs_id);
    if (!vs || !fs || !vs->compile_ok || !fs->compile_ok) {
        pr->link_ok = 0;
        strcpy(pr->info_log, "program requires compiled vertex and fragment shaders");
        return 0;
    }
    pr->link_ok = 1;
    pr->info_log[0] = '\0';
    if (vs->source) {
        sw_collect_shader_samplers(pr, vs->source, vs->source_len);
    }
    if (fs->source) {
        sw_collect_shader_samplers(pr, fs->source, fs->source_len);
    }
    return 1;
}

int32_t webgl_bridge_get_program_info_log(uint32_t handle, uint32_t prog_id, WebGlBytesRw dst) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0 || !webgl_internal_bytes_rw_valid(dst)) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (dst.len == 0) {
            return 0;
        }
        WebGlSizei out_len = 0;
        c->gl.glGetProgramInfoLog(prog_id, (WebGlSizei)dst.len, &out_len, (char *)dst.data);
        return out_len > 0 ? out_len : 0;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr) {
        return 0;
    }
    return webgl_internal_copy_str_to_slice(pr->info_log, dst);
}

void webgl_bridge_use_program(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->bound_program = prog_id;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glUseProgram(prog_id);
    }
}

int32_t webgl_bridge_get_attrib_location(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 ||
        !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        return c->gl.glGetAttribLocation(prog_id, name_buf);
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    if (!vs || !webgl_internal_source_contains_ident(vs->source, vs->source_len, name_buf, (size_t)name.len)) {
        return -1;
    }
    return webgl_internal_sw_hash_location(name_buf, (size_t)name.len) & 15;
}

int32_t webgl_bridge_get_uniform_location(uint32_t handle, uint32_t prog_id, WebGlBytesRo name) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    char name_buf[WEBGL_MAX_NAME_BYTES];
    if (!c || prog_id == 0 || name.len <= 0 ||
        !webgl_internal_copy_cstr_bounded(name, name_buf, sizeof(name_buf))) {
        return -1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        return c->gl.glGetUniformLocation(prog_id, name_buf);
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return -1;
    }
    SwShader *vs = webgl_internal_sw_find_shader(c, pr->vs_id);
    SwShader *fs = webgl_internal_sw_find_shader(c, pr->fs_id);
    int found = 0;
    if (vs && webgl_internal_source_contains_ident(vs->source, vs->source_len, name_buf, (size_t)name.len)) {
        found = 1;
    }
    if (!found && fs && webgl_internal_source_contains_ident(fs->source, fs->source_len, name_buf, (size_t)name.len)) {
        found = 1;
    }
    return found ? webgl_internal_sw_hash_location(name_buf, (size_t)name.len) : -1;
}

static int is_sampler_gl_type(WebGlEnum t) {
    return t == 0x8B5Eu /* SAMPLER_2D */ ||
           t == 0x8B5Fu /* SAMPLER_3D */ ||
           t == 0x8B60u /* SAMPLER_CUBE */ ||
           t == 0x8B62u /* SAMPLER_2D_SHADOW */ ||
           t == 0x8DC1u /* SAMPLER_2D_ARRAY */ ||
           t == 0x8DC4u /* SAMPLER_2D_ARRAY_SHADOW */ ||
           t == 0x8DC5u /* SAMPLER_CUBE_SHADOW */ ||
           t == 0x8DCAu /* INT_SAMPLER_2D */ ||
           t == 0x8DCBu /* INT_SAMPLER_3D */ ||
           t == 0x8DCCu /* INT_SAMPLER_CUBE */ ||
           t == 0x8DCFu /* INT_SAMPLER_2D_ARRAY */ ||
           t == 0x8DD2u /* UNSIGNED_INT_SAMPLER_2D */ ||
           t == 0x8DD3u /* UNSIGNED_INT_SAMPLER_3D */ ||
           t == 0x8DD4u /* UNSIGNED_INT_SAMPLER_CUBE */ ||
           t == 0x8DD7u /* UNSIGNED_INT_SAMPLER_2D_ARRAY */;
}

static void format_indexed_uniform_name(const char *base, size_t base_len, WebGlInt index, char *dst, size_t cap) {
    char digits[16];
    int dn = 0;
    uint32_t v = (uint32_t)index;
    do {
        digits[dn++] = (char)('0' + (v % 10u));
        v /= 10u;
    } while (v > 0u && dn < 15);
    size_t need = base_len + 1u + (size_t)dn + 1u;
    if (need >= cap) {
        dst[0] = '\0';
        return;
    }
    memcpy(dst, base, base_len);
    size_t pos = base_len;
    dst[pos++] = '[';
    for (int k = dn - 1; k >= 0; k--) {
        dst[pos++] = digits[k];
    }
    dst[pos++] = ']';
    dst[pos] = '\0';
}

uint32_t webgl_bridge_program_sampler_units_mask(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0u;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlInt count = 0;
        c->gl.glGetProgramiv(prog_id, WEBGL_GL_ACTIVE_UNIFORMS, &count);
        if (count <= 0) {
            return 0u;
        }
        uint32_t mask = 0u;
        for (WebGlInt i = 0; i < count; i++) {
            char name[256];
            WebGlSizei nlen = 0;
            WebGlInt sz = 0;
            WebGlEnum utype = 0;
            name[0] = '\0';
            c->gl.glGetActiveUniform(prog_id, (WebGlUint)i, (WebGlSizei)sizeof(name), &nlen, &sz, &utype, name);
            if (!is_sampler_gl_type(utype) || nlen <= 0) {
                continue;
            }
            if (sz <= 1) {
                WebGlInt loc = c->gl.glGetUniformLocation(prog_id, name);
                if (loc >= 0) {
                    WebGlInt unit = 0;
                    c->gl.glGetUniformiv(prog_id, loc, &unit);
                    if (unit >= 0 && unit < 32) {
                        mask |= (1u << (uint32_t)unit);
                    }
                }
            } else {
                size_t blen = strlen(name);
                if (blen >= 3u && name[blen - 3u] == '[' && name[blen - 2u] == '0' && name[blen - 1u] == ']') {
                    blen -= 3u;
                }
                WebGlInt elems = sz > 128 ? 128 : sz;
                for (WebGlInt e = 0; e < elems; e++) {
                    char elem_name[280];
                    format_indexed_uniform_name(name, blen, e, elem_name, sizeof(elem_name));
                    if (elem_name[0] == '\0') {
                        continue;
                    }
                    WebGlInt loc = c->gl.glGetUniformLocation(prog_id, elem_name);
                    if (loc >= 0) {
                        WebGlInt unit = 0;
                        c->gl.glGetUniformiv(prog_id, loc, &unit);
                        if (unit >= 0 && unit < 32) {
                            mask |= (1u << (uint32_t)unit);
                        }
                    }
                }
            }
        }
        return mask;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, prog_id);
    if (!pr || !pr->link_ok) {
        return 0u;
    }
    uint32_t mask = 0u;
    for (uint32_t i = 0; i < pr->sampler_count; i++) {
        int32_t unit = pr->sampler_units[i];
        if (unit >= 0 && unit < 32) {
            mask |= (1u << (uint32_t)unit);
        }
    }
    return mask;
}

static uint32_t attrib_gl_type_slots(WebGlEnum atype) {
    if (atype == 0x8B5Au || atype == 0x8B65u || atype == 0x8B66u) { return 2u; } // MAT2, MAT2x3, MAT2x4
    if (atype == 0x8B5Bu || atype == 0x8B67u || atype == 0x8B68u) { return 3u; } // MAT3, MAT3x2, MAT3x4
    if (atype == 0x8B5Cu || atype == 0x8B69u || atype == 0x8B6Au) { return 4u; } // MAT4, MAT4x2, MAT4x3
    return 1u;
}

uint32_t webgl_bridge_program_active_attribs_mask(uint32_t handle, uint32_t prog_id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || prog_id == 0) {
        return 0xFFFFu;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return 0xFFFFu;
    }
    WebGlInt count = 0;
    c->gl.glGetProgramiv(prog_id, WEBGL_GL_ACTIVE_ATTRIBUTES, &count);
    if (count <= 0) {
        return 0u;
    }
    uint32_t mask = 0u;
    for (WebGlInt i = 0; i < count; i++) {
        char name[256];
        WebGlSizei nlen = 0;
        WebGlInt sz = 0;
        WebGlEnum atype = 0;
        name[0] = '\0';
        c->gl.glGetActiveAttrib(prog_id, (WebGlUint)i, (WebGlSizei)sizeof(name), &nlen, &sz, &atype, name);
        if (nlen <= 0) {
            continue;
        }
        WebGlInt loc = c->gl.glGetAttribLocation(prog_id, name);
        if (loc < 0) {
            continue;
        }
        uint32_t cols = attrib_gl_type_slots(atype);
        uint32_t total = cols * (sz > 1 ? (uint32_t)sz : 1u);
        for (uint32_t k = 0; k < total; k++) {
            uint32_t slot = (uint32_t)loc + k;
            if (slot < 16u) {
                mask |= (1u << slot);
            }
        }
    }
    return mask;
}

void webgl_bridge_uniform1i(uint32_t handle, int32_t loc, int32_t v0) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glUniform1i(loc, v0);
        return;
    }
    SwProgram *pr = webgl_internal_sw_find_program(c, c->bound_program);
    if (!pr) {
        return;
    }
    for (uint32_t i = 0; i < pr->sampler_count; i++) {
        if (pr->sampler_locs[i] == loc) {
            pr->sampler_units[i] = v0;
            return;
        }
    }
}

void webgl_bridge_uniform1f(uint32_t handle, int32_t loc, float v0) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform1f(loc, v0);
}

void webgl_bridge_uniform2f(uint32_t handle, int32_t loc, float v0, float v1) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform2f(loc, v0, v1);
}

void webgl_bridge_uniform3f(uint32_t handle, int32_t loc, float v0, float v1, float v2) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform3f(loc, v0, v1, v2);
}

void webgl_bridge_uniform4f(uint32_t handle, int32_t loc, float v0, float v1, float v2, float v3) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glUniform4f(loc, v0, v1, v2, v3);
}

void webgl_bridge_uniform_matrix4fv(uint32_t handle, int32_t loc, int32_t transpose, WebGlFloatsRo value) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || loc < 0 || !webgl_internal_floats_ro_valid(value) || value.len < 16 || (value.len % 16) != 0) {
        return;
    }
    if (!webgl_internal_is_angle_ctx(c)) {
        return;
    }
    WebGlSizei mat_count = (WebGlSizei)(value.len / 16);
    c->gl.glUniformMatrix4fv(loc, mat_count, transpose ? 1u : 0u, value.data);
}

// ---- Textures & Samplers ---------------------------------------------------

uint32_t webgl_bridge_create_texture(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenTextures(1, &id);
        return id;
    }
    if (!c->sw_textures) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_TEXTURES; i++) {
        if (!c->sw_textures[i].active) {
            SwTexture *t = &c->sw_textures[i];
            memset(t, 0, sizeof(*t));
            t->active = 1;
            t->id = c->next_sw_id++;
            t->depth = 1u;
            t->internal_format = WEBGL_GL_RGBA;
            t->min_filter = WEBGL_GL_NEAREST_MIPMAP_LINEAR;
            t->mag_filter = WEBGL_GL_LINEAR;
            t->wrap_s = WEBGL_GL_REPEAT;
            t->wrap_t = WEBGL_GL_REPEAT;
            t->wrap_r = WEBGL_GL_REPEAT;
            t->max_level = 1000;
            t->min_lod = -1000.0f;
            t->max_lod = 1000.0f;
            t->compare_mode = (int32_t)WEBGL_GL_NONE;
            t->compare_func = WEBGL_GL_LEQUAL;
            t->max_anisotropy = 1.0f;
            return t->id;
        }
    }
    return 0;
}

static void sw_detach_fbo_object(BridgeCtx *c, uint32_t obj_id, int is_rbo) {
    if (!c->sw_fbos || obj_id == 0) {
        return;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_FBOS; i++) {
        SwFbo *fb = &c->sw_fbos[i];
        if (!fb->active) {
            continue;
        }
        for (uint32_t a = 0; a < 16u; a++) {
            if (fb->color_attachments[a] == obj_id && fb->color_is_rbo[a] == is_rbo) {
                fb->color_attachments[a] = 0;
                fb->color_is_rbo[a] = 0;
            }
        }
        if (fb->depth_att == obj_id && fb->depth_is_rbo == is_rbo) {
            fb->depth_att = 0;
            fb->depth_is_rbo = 0;
        }
        if (fb->stencil_att == obj_id && fb->stencil_is_rbo == is_rbo) {
            fb->stencil_att = 0;
            fb->stencil_is_rbo = 0;
        }
        if (fb->depth_stencil_att == obj_id && fb->depth_stencil_is_rbo == is_rbo) {
            fb->depth_stencil_att = 0;
            fb->depth_stencil_is_rbo = 0;
        }
    }
}

void webgl_bridge_delete_texture(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    for (uint32_t i = 0; i < 32u; i++) {
        if (c->bound_tex_2d[i] == id) { c->bound_tex_2d[i] = 0; }
        if (c->bound_tex_cube[i] == id) { c->bound_tex_cube[i] = 0; }
        if (c->bound_tex_3d[i] == id) { c->bound_tex_3d[i] = 0; }
        if (c->bound_tex_2d_array[i] == id) { c->bound_tex_2d_array[i] = 0; }
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint tid = id;
        c->gl.glDeleteTextures(1, &tid);
        return;
    }
    sw_detach_fbo_object(c, id, 0);
    SwTexture *t = webgl_internal_sw_find_texture(c, id);
    if (t) {
        free(t->rgba);
        memset(t, 0, sizeof(*t));
    }
}

void webgl_bridge_active_texture(uint32_t handle, uint32_t unit_enum) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (unit_enum >= WEBGL_GL_TEXTURE0 && unit_enum < WEBGL_GL_TEXTURE0 + 32u) {
        c->active_tex_unit = unit_enum - WEBGL_GL_TEXTURE0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glActiveTexture(unit_enum);
    }
}

void webgl_bridge_bind_texture(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    uint32_t u = c->active_tex_unit < 32u ? c->active_tex_unit : 0u;
    if (target == WEBGL_GL_TEXTURE_2D) {
        c->bound_tex_2d[u] = id;
    } else if (target == WEBGL_GL_TEXTURE_CUBE_MAP) {
        c->bound_tex_cube[u] = id;
    } else if (target == WEBGL_GL_TEXTURE_3D) {
        c->bound_tex_3d[u] = id;
    } else if (target == WEBGL_GL_TEXTURE_2D_ARRAY) {
        c->bound_tex_2d_array[u] = id;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glBindTexture(target, id);
        return;
    }
    SwTexture *t = webgl_internal_sw_find_texture(c, id);
    if (t && t->target == 0) {
        t->target = target;
    }
}

static void sw_copy_unpacked_rgba_rows(
    const BridgeCtx *c,
    uint8_t         *dst_rgba,
    uint32_t         dst_w,
    int32_t          xoffset,
    int32_t          yoffset,
    int32_t          width,
    int32_t          height,
    const uint8_t   *src,
    size_t           src_len,
    int              src_tight
) {
    if (!dst_rgba || !src || width <= 0 || height <= 0 || xoffset < 0 || yoffset < 0) {
        return;
    }
    uint64_t row_raw = (uint64_t)(uint32_t)width * 4u;
    uint64_t row_stride = row_raw;
    uint64_t base_off = 0u;
    if (!src_tight) {
        uint64_t align = (c->unpack_alignment == 1 || c->unpack_alignment == 2 ||
                          c->unpack_alignment == 4 || c->unpack_alignment == 8)
            ? (uint64_t)(uint32_t)c->unpack_alignment : 4u;
        uint64_t row_pixels = (c->unpack_row_length > 0)
            ? (uint64_t)(uint32_t)c->unpack_row_length : (uint64_t)(uint32_t)width;
        uint64_t skip_px = (c->unpack_skip_pixels > 0) ? (uint64_t)(uint32_t)c->unpack_skip_pixels : 0u;
        uint64_t skip_rows = (c->unpack_skip_rows > 0) ? (uint64_t)(uint32_t)c->unpack_skip_rows : 0u;
        if (row_pixels > (uint64_t)src_len / 4u) {
            return;
        }
        uint64_t row_unaligned = row_pixels * 4u;
        if (row_unaligned > UINT64_MAX - align) {
            return;
        }
        row_stride = ((row_unaligned + align - 1u) / align) * align;
        if (row_stride == 0 || skip_rows > (uint64_t)src_len / row_stride ||
            skip_px > (uint64_t)src_len / 4u) {
            return;
        }
        uint64_t skip_rows_bytes = skip_rows * row_stride;
        uint64_t skip_px_bytes = skip_px * 4u;
        if (skip_rows_bytes > (uint64_t)src_len || skip_px_bytes > (uint64_t)src_len - skip_rows_bytes) {
            return;
        }
        base_off = skip_rows_bytes + skip_px_bytes;
    }
    uint64_t rem = (uint64_t)src_len - base_off;
    if (height > 1 && (uint64_t)(uint32_t)(height - 1) > rem / row_stride) {
        return;
    }
    uint64_t last_y_off = (uint64_t)(uint32_t)(height - 1) * row_stride;
    if (last_y_off > rem || row_raw > rem - last_y_off) {
        return;
    }
    for (int32_t row = 0; row < height; row++) {
        size_t dst_off = ((size_t)(yoffset + row) * (size_t)dst_w + (size_t)xoffset) * 4u;
        size_t src_off = (size_t)(base_off + (uint64_t)(uint32_t)row * row_stride);
        memcpy(dst_rgba + dst_off, src + src_off, (size_t)row_raw);
    }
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(pixels)) {
        return;
    }
    int allocated = 0;
    uint8_t *transformed = NULL;
    if (pixels.len > 0 && width > 0 && height > 0 && c->bound_pixel_unpack_buf == 0) {
        transformed = webgl_internal_prepare_unpack_pixels_ex(
            c, (uint32_t)width, (uint32_t)height, 1u, format, pixel_type,
            pixels.data, (size_t)pixels.len, 0, &allocated
        );
    }
    const uint8_t *src_ptr = transformed ? transformed : pixels.data;

    if (webgl_internal_is_angle_ctx(c)) {
        if (pixels.len > 0 || width <= 0 || height <= 0 || c->bound_pixel_unpack_buf != 0) {
            const void *ptr = pixels.len > 0 ? (const void *)src_ptr : NULL;
            if (transformed) {
                webgl_internal_push_tight_unpack(c, 0);
            }
            c->gl.glTexImage2D(target, level, (WebGlInt)internal_format, width, height, border, format, pixel_type, ptr);
            if (transformed) {
                webgl_internal_pop_tight_unpack(c, 0);
            }
            if (allocated) {
                free(transformed);
            }
            return;
        }
        // WebGL security spec: zero-initialize texture memory when pixels is empty/null.
        size_t bpp = webgl_internal_tex_bpp(format, pixel_type);
        size_t align = (c->unpack_alignment > 0) ? (size_t)c->unpack_alignment : 4u;
        uint64_t row_raw = (uint64_t)(uint32_t)width * (uint64_t)(bpp > 0 ? bpp : 4u);
        uint64_t row_stride = ((row_raw + align - 1u) / align) * align;
        uint64_t total = row_stride * (uint64_t)(uint32_t)height;
        uint8_t *zeros = (total > 0 && total <= WEBGL_MAX_FB_BYTES) ? (uint8_t *)calloc(1, (size_t)total) : NULL;
        int reset_unpack = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES3) &&
            (c->unpack_row_length != 0 || c->unpack_skip_pixels != 0 || c->unpack_skip_rows != 0);
        if (reset_unpack) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, 0);
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, 0);
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, 0);
        }
        c->gl.glTexImage2D(target, level, (WebGlInt)internal_format, width, height, border, format, pixel_type, zeros);
        if (reset_unpack) {
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_ROW_LENGTH, c->unpack_row_length);
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_PIXELS, c->unpack_skip_pixels);
            c->gl.glPixelStorei(WEBGL_GL_UNPACK_SKIP_ROWS, c->unpack_skip_rows);
        }
        free(zeros);
        if (allocated) {
            free(transformed);
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || level != 0 || width < 0 || height < 0) {
        if (allocated) {
            free(transformed);
        }
        return;
    }
    t->width = (uint32_t)width;
    t->height = (uint32_t)height;
    t->internal_format = internal_format;
    free(t->rgba);
    t->rgba = NULL;
    t->rgba_bytes = 0;
    if (format == WEBGL_GL_RGBA && pixel_type == WEBGL_GL_UNSIGNED_BYTE && width > 0 && height > 0) {
        size_t rb = 0;
        if (webgl_internal_calc_rgba_bytes((uint32_t)width, (uint32_t)height, &rb)) {
            t->rgba = (uint8_t *)calloc(1, rb);
            if (t->rgba) {
                t->rgba_bytes = rb;
                if (pixels.len > 0 && src_ptr) {
                    size_t avail_len = transformed ? rb : (size_t)pixels.len;
                    sw_copy_unpacked_rgba_rows(
                        c, t->rgba, t->width, 0, 0, width, height, src_ptr, avail_len, transformed ? 1 : 0
                    );
                }
            }
        }
    }
    if (allocated) {
        free(transformed);
    }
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_ro_valid(pixels) || pixels.len == 0) {
        return;
    }
    int allocated = 0;
    uint8_t *transformed = NULL;
    if (width > 0 && height > 0 && c->bound_pixel_unpack_buf == 0) {
        transformed = webgl_internal_prepare_unpack_pixels_ex(
            c, (uint32_t)width, (uint32_t)height, 1u, format, pixel_type,
            pixels.data, (size_t)pixels.len, 0, &allocated
        );
    }
    const uint8_t *src_ptr = transformed ? transformed : pixels.data;

    if (webgl_internal_is_angle_ctx(c)) {
        if (transformed) {
            webgl_internal_push_tight_unpack(c, 0);
        }
        c->gl.glTexSubImage2D(target, level, xoffset, yoffset, width, height, format, pixel_type, src_ptr);
        if (transformed) {
            webgl_internal_pop_tight_unpack(c, 0);
        }
        if (allocated) {
            free(transformed);
        }
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t || !t->rgba || level != 0 || format != WEBGL_GL_RGBA || pixel_type != WEBGL_GL_UNSIGNED_BYTE) {
        if (allocated) {
            free(transformed);
        }
        return;
    }
    if (xoffset < 0 || yoffset < 0 || width <= 0 || height <= 0) {
        if (allocated) {
            free(transformed);
        }
        return;
    }
    if ((uint64_t)xoffset + (uint64_t)width > t->width || (uint64_t)yoffset + (uint64_t)height > t->height) {
        if (allocated) {
            free(transformed);
        }
        return;
    }
    size_t avail_len = transformed ? ((size_t)(uint32_t)width * (size_t)(uint32_t)height * 4u) : (size_t)pixels.len;
    sw_copy_unpacked_rgba_rows(
        c, t->rgba, t->width, xoffset, yoffset, width, height, src_ptr, avail_len, transformed ? 1 : 0
    );
    if (allocated) {
        free(transformed);
    }
}

void webgl_bridge_tex_parameteri(uint32_t handle, uint32_t target, uint32_t pname, int32_t param) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glTexParameteri(target, pname, param);
        return;
    }
    SwTexture *t = webgl_internal_sw_bound_texture(c, target);
    if (!t) {
        return;
    }
    if (pname == WEBGL_GL_TEXTURE_MIN_FILTER) { t->min_filter = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAG_FILTER) { t->mag_filter = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_S) { t->wrap_s = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_T) { t->wrap_t = param; }
    else if (pname == WEBGL_GL_TEXTURE_WRAP_R) { t->wrap_r = param; }
    else if (pname == WEBGL_GL_TEXTURE_BASE_LEVEL) { t->base_level = param; }
    else if (pname == WEBGL_GL_TEXTURE_MAX_LEVEL) { t->max_level = param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_MODE) { t->compare_mode = param; }
    else if (pname == WEBGL_GL_TEXTURE_COMPARE_FUNC) { t->compare_func = param; }
}

void webgl_bridge_generate_mipmap(uint32_t handle, uint32_t target) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glGenerateMipmap(target);
}

uint32_t webgl_bridge_create_sampler(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glGenSamplers) {
        WebGlUint id = 0;
        c->gl.glGenSamplers(1, &id);
        return id;
    }
    if (!c->sw_samplers) {
        return c->next_sw_id++;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_SAMPLERS; i++) {
        if (!c->sw_samplers[i].active) {
            SwSampler *s = &c->sw_samplers[i];
            memset(s, 0, sizeof(*s));
            s->active = 1;
            s->id = c->next_sw_id++;
            s->min_filter = WEBGL_GL_NEAREST_MIPMAP_LINEAR;
            s->mag_filter = WEBGL_GL_LINEAR;
            s->wrap_s = WEBGL_GL_REPEAT;
            s->wrap_t = WEBGL_GL_REPEAT;
            s->wrap_r = WEBGL_GL_REPEAT;
            s->min_lod = -1000.0f;
            s->max_lod = 1000.0f;
            s->compare_mode = (int32_t)WEBGL_GL_NONE;
            s->compare_func = WEBGL_GL_LEQUAL;
            s->max_anisotropy = 1.0f;
            return s->id;
        }
    }
    return 0;
}

void webgl_bridge_delete_sampler(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    for (uint32_t i = 0; i < 32u; i++) {
        if (c->bound_samplers[i] == id) { c->bound_samplers[i] = 0; }
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->gl.glDeleteSamplers) {
            WebGlUint sid = id;
            c->gl.glDeleteSamplers(1, &sid);
        }
        return;
    }
    SwSampler *s = webgl_internal_sw_find_sampler(c, id);
    if (s) {
        memset(s, 0, sizeof(*s));
    }
}

void webgl_bridge_bind_sampler(uint32_t handle, uint32_t unit, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (unit < 32u) {
        c->bound_samplers[unit] = id;
    }
    if (webgl_internal_is_angle_ctx(c) && c->gl.glBindSampler) {
        c->gl.glBindSampler(unit, id);
    }
}

// ---- VAOs & Vertex Attributes ----------------------------------------------

uint32_t webgl_bridge_create_vertex_array(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint id = 0;
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glGenVertexArraysOES) {
            c->gl.glGenVertexArraysOES(1, &id);
        } else if (c->gl.glGenVertexArrays) {
            c->gl.glGenVertexArrays(1, &id);
        } else if (c->gl.glGenVertexArraysOES) {
            c->gl.glGenVertexArraysOES(1, &id);
        } else {
            goto sw_vao_alloc;
        }
        if (id != 0) {
            (void)sw_ensure_shadow_vao(c, id);
        }
        return id;
    }
sw_vao_alloc:
    if (!c->sw_vaos) {
        return c->next_sw_id++;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_VAOS; i++) {
        if (!c->sw_vaos[i].active) {
            memset(&c->sw_vaos[i], 0, sizeof(c->sw_vaos[i]));
            c->sw_vaos[i].active = 1;
            c->sw_vaos[i].id = c->next_sw_id++;
            return c->sw_vaos[i].id;
        }
    }
    return 0;
}

void webgl_bridge_delete_vertex_array(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_vao == id) {
        c->bound_vao = 0;
    }
    SwVao *v = webgl_internal_sw_find_vao(c, id);
    if (v) {
        memset(v, 0, sizeof(*v));
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint vid = id;
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glDeleteVertexArraysOES) {
            c->gl.glDeleteVertexArraysOES(1, &vid);
        } else if (c->gl.glDeleteVertexArrays) {
            c->gl.glDeleteVertexArrays(1, &vid);
        } else if (c->gl.glDeleteVertexArraysOES) {
            c->gl.glDeleteVertexArraysOES(1, &vid);
        }
    }
}

void webgl_bridge_bind_vertex_array(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->bound_vao = id;
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glBindVertexArrayOES) {
            c->gl.glBindVertexArrayOES(id);
        } else if (c->gl.glBindVertexArray) {
            c->gl.glBindVertexArray(id);
        } else if (c->gl.glBindVertexArrayOES) {
            c->gl.glBindVertexArrayOES(id);
        }
    }
}

void webgl_bridge_enable_vertex_attrib_array(uint32_t handle, uint32_t index) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glEnableVertexAttribArray(index);
}

void webgl_bridge_disable_vertex_attrib_array(uint32_t handle, uint32_t index) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    c->gl.glVertexAttribPointer(index, size, data_type, normalized ? 1u : 0u, stride, ptr);
}

// ---- Framebuffers & Renderbuffers ------------------------------------------

uint32_t webgl_bridge_create_framebuffer(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenFramebuffers(1, &id);
        return id;
    }
    if (!c->sw_fbos) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_FBOS; i++) {
        if (!c->sw_fbos[i].active) {
            SwFbo *fb = &c->sw_fbos[i];
            memset(fb, 0, sizeof(*fb));
            fb->active = 1;
            fb->id = c->next_sw_id++;
            fb->draw_buffers[0] = WEBGL_GL_COLOR_ATTACHMENT0;
            fb->read_buffer = WEBGL_GL_COLOR_ATTACHMENT0;
            return fb->id;
        }
    }
    return 0;
}

void webgl_bridge_delete_framebuffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_draw_fbo == id) { c->bound_draw_fbo = 0; }
    if (c->bound_read_fbo == id) { c->bound_read_fbo = 0; }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint fid = id;
        c->gl.glDeleteFramebuffers(1, &fid);
        return;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, id);
    if (fb) {
        memset(fb, 0, sizeof(*fb));
    }
}

void webgl_bridge_bind_framebuffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (target == WEBGL_GL_FRAMEBUFFER) {
        c->bound_draw_fbo = id;
        c->bound_read_fbo = id;
    } else if (target == WEBGL_GL_DRAW_FRAMEBUFFER) {
        c->bound_draw_fbo = id;
    } else if (target == WEBGL_GL_READ_FRAMEBUFFER) {
        c->bound_read_fbo = id;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) {
            WebGlUint real_id = (id == 0) ? c->default_fbo : id;
            c->gl.glBindFramebuffer(WEBGL_GL_FRAMEBUFFER, real_id);
        } else if (id == 0 && c->default_msaa_active) {
            if (target == WEBGL_GL_FRAMEBUFFER) {
                c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, c->default_msaa_fbo);
                c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, c->default_fbo);
            } else if (target == WEBGL_GL_DRAW_FRAMEBUFFER) {
                c->gl.glBindFramebuffer(WEBGL_GL_DRAW_FRAMEBUFFER, c->default_msaa_fbo);
            } else if (target == WEBGL_GL_READ_FRAMEBUFFER) {
                c->gl.glBindFramebuffer(WEBGL_GL_READ_FRAMEBUFFER, c->default_fbo);
            }
        } else {
            WebGlUint real_id = (id == 0) ? c->default_fbo : id;
            c->gl.glBindFramebuffer(target, real_id);
        }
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlEnum real_target = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) ? WEBGL_GL_FRAMEBUFFER : target;
        c->gl.glFramebufferTexture2D(real_target, attachment, tex_target, tex_id, level);
        return;
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    SwFbo *fb = webgl_internal_sw_find_fbo(c, fbo_id);
    if (!fb) {
        return;
    }
    if (attachment >= WEBGL_GL_COLOR_ATTACHMENT0 && attachment <= WEBGL_GL_COLOR_ATTACHMENT15) {
        uint32_t ci = attachment - WEBGL_GL_COLOR_ATTACHMENT0;
        fb->color_attachments[ci] = tex_id;
        fb->color_is_rbo[ci] = 0;
    } else if (attachment == WEBGL_GL_DEPTH_ATTACHMENT) {
        fb->depth_att = tex_id;
        fb->depth_is_rbo = 0;
    } else if (attachment == WEBGL_GL_STENCIL_ATTACHMENT) {
        fb->stencil_att = tex_id;
        fb->stencil_is_rbo = 0;
    } else if (attachment == WEBGL_GL_DEPTH_STENCIL_ATTACHMENT) {
        fb->depth_stencil_att = tex_id;
        fb->depth_stencil_is_rbo = 0;
    }
}

void webgl_bridge_framebuffer_renderbuffer(
    uint32_t handle,
    uint32_t target,
    uint32_t attachment,
    uint32_t rbo_target,
    uint32_t rbo_id
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlEnum real_target = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) ? WEBGL_GL_FRAMEBUFFER : target;
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && attachment == WEBGL_GL_DEPTH_STENCIL_ATTACHMENT) {
            c->gl.glFramebufferRenderbuffer(real_target, WEBGL_GL_DEPTH_ATTACHMENT, rbo_target, rbo_id);
            c->gl.glFramebufferRenderbuffer(real_target, WEBGL_GL_STENCIL_ATTACHMENT, rbo_target, rbo_id);
        } else {
            c->gl.glFramebufferRenderbuffer(real_target, attachment, rbo_target, rbo_id);
        }
        return;
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    SwFbo *fb = webgl_internal_sw_find_fbo(c, fbo_id);
    if (!fb) {
        return;
    }
    if (attachment >= WEBGL_GL_COLOR_ATTACHMENT0 && attachment <= WEBGL_GL_COLOR_ATTACHMENT15) {
        uint32_t ci = attachment - WEBGL_GL_COLOR_ATTACHMENT0;
        fb->color_attachments[ci] = rbo_id;
        fb->color_is_rbo[ci] = 1;
    } else if (attachment == WEBGL_GL_DEPTH_ATTACHMENT) {
        fb->depth_att = rbo_id;
        fb->depth_is_rbo = 1;
    } else if (attachment == WEBGL_GL_STENCIL_ATTACHMENT) {
        fb->stencil_att = rbo_id;
        fb->stencil_is_rbo = 1;
    } else if (attachment == WEBGL_GL_DEPTH_STENCIL_ATTACHMENT) {
        fb->depth_stencil_att = rbo_id;
        fb->depth_stencil_is_rbo = 1;
    }
}

uint32_t webgl_bridge_check_framebuffer_status(uint32_t handle, uint32_t target) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlEnum real_target = (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2) ? WEBGL_GL_FRAMEBUFFER : target;
        return c->gl.glCheckFramebufferStatus(real_target);
    }
    uint32_t fbo_id = (target == WEBGL_GL_READ_FRAMEBUFFER) ? c->bound_read_fbo : c->bound_draw_fbo;
    if (fbo_id == 0) {
        return WEBGL_GL_FRAMEBUFFER_COMPLETE;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, fbo_id);
    if (!fb) {
        return WEBGL_GL_FRAMEBUFFER_INCOMPLETE_MISSING;
    }
    int has_any = (fb->depth_att != 0 || fb->stencil_att != 0 || fb->depth_stencil_att != 0);
    for (uint32_t i = 0; i < 16u && !has_any; i++) {
        if (fb->color_attachments[i] != 0) {
            has_any = 1;
        }
    }
    return has_any ? WEBGL_GL_FRAMEBUFFER_COMPLETE : WEBGL_GL_FRAMEBUFFER_INCOMPLETE_MISSING;
}

uint32_t webgl_bridge_create_renderbuffer(uint32_t handle) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint id = 0;
        c->gl.glGenRenderbuffers(1, &id);
        return id;
    }
    if (!c->sw_rbos) {
        return 0;
    }
    for (uint32_t i = 0; i < WEBGL_MAX_SW_RBOS; i++) {
        if (!c->sw_rbos[i].active) {
            memset(&c->sw_rbos[i], 0, sizeof(c->sw_rbos[i]));
            c->sw_rbos[i].active = 1;
            c->sw_rbos[i].id = c->next_sw_id++;
            return c->sw_rbos[i].id;
        }
    }
    return 0;
}

void webgl_bridge_delete_renderbuffer(uint32_t handle, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || id == 0) {
        return;
    }
    if (c->bound_rbo == id) {
        c->bound_rbo = 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlUint rid = id;
        c->gl.glDeleteRenderbuffers(1, &rid);
        return;
    }
    sw_detach_fbo_object(c, id, 1);
    SwRbo *r = webgl_internal_sw_find_rbo(c, id);
    if (r) {
        memset(r, 0, sizeof(*r));
    }
}

void webgl_bridge_bind_renderbuffer(uint32_t handle, uint32_t target, uint32_t id) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->bound_rbo = id;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glBindRenderbuffer(target, id);
    }
}

void webgl_bridge_renderbuffer_storage(
    uint32_t handle,
    uint32_t target,
    uint32_t internal_format,
    int32_t  width,
    int32_t  height
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        WebGlEnum real_fmt = internal_format;
        if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && internal_format == WEBGL_GL_DEPTH_STENCIL) {
            real_fmt = WEBGL_GL_DEPTH24_STENCIL8;
        }
        c->gl.glRenderbufferStorage(target, real_fmt, width, height);
        return;
    }
    SwRbo *r = webgl_internal_sw_find_rbo(c, c->bound_rbo);
    if (r && width >= 0 && height >= 0) {
        r->internal_format = internal_format;
        r->width = (uint32_t)width;
        r->height = (uint32_t)height;
        r->samples = 0;
    }
}

// ---- State, Clear, Draw & Offscreen RGBA Readback --------------------------

void webgl_bridge_viewport(uint32_t handle, int32_t x, int32_t y, int32_t w, int32_t h) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->viewport_x = x;
    c->viewport_y = y;
    c->viewport_w = w;
    c->viewport_h = h;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glViewport(x, y, w, h);
    }
}

void webgl_bridge_scissor(uint32_t handle, int32_t x, int32_t y, int32_t w, int32_t h) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->scissor_x = x;
    c->scissor_y = y;
    c->scissor_w = w;
    c->scissor_h = h;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glScissor(x, y, w, h);
    }
}

void webgl_bridge_clear_color(uint32_t handle, float r, float g, float b, float a) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->clear_r = r;
    c->clear_g = g;
    c->clear_b = b;
    c->clear_a = a;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glClearColor(r, g, b, a);
    }
}

void webgl_bridge_clear_depth(uint32_t handle, float depth) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->clear_depth = depth;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glClearDepthf(depth);
    }
}

void webgl_bridge_clear_stencil(uint32_t handle, int32_t s) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    c->clear_stencil = s;
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glClearStencil(s);
    }
}

static void sw_clear_rgba_target(BridgeCtx *c, uint8_t *buf, uint32_t w, uint32_t h, int force_opaque) {
    if (!buf || w == 0 || h == 0) {
        return;
    }
    int64_t x0 = 0;
    int64_t y0 = 0;
    int64_t x1 = (int64_t)w;
    int64_t y1 = (int64_t)h;
    if (c->scissor_enabled) {
        int64_t sx0 = (int64_t)c->scissor_x;
        int64_t sy0 = (int64_t)c->scissor_y;
        int64_t sx1 = sx0 + (int64_t)c->scissor_w;
        int64_t sy1 = sy0 + (int64_t)c->scissor_h;
        if (sx0 > x0) { x0 = sx0; }
        if (sy0 > y0) { y0 = sy0; }
        if (sx1 < x1) { x1 = sx1; }
        if (sy1 < y1) { y1 = sy1; }
    }
    if (x0 >= x1 || y0 >= y1) {
        return;
    }
    uint8_t r8 = webgl_internal_float_to_u8(c->clear_r);
    uint8_t g8 = webgl_internal_float_to_u8(c->clear_g);
    uint8_t b8 = webgl_internal_float_to_u8(c->clear_b);
    uint8_t a8 = force_opaque ? 255u : webgl_internal_float_to_u8(c->clear_a);
    int mr = c->color_mask[0];
    int mg = c->color_mask[1];
    int mb = c->color_mask[2];
    int ma = force_opaque ? 1 : c->color_mask[3];
    for (int64_t y = y0; y < y1; y++) {
        size_t row_off = (size_t)y * (size_t)w * 4u;
        for (int64_t x = x0; x < x1; x++) {
            size_t px = row_off + (size_t)x * 4u;
            if (mr) { buf[px + 0] = r8; }
            if (mg) { buf[px + 1] = g8; }
            if (mb) { buf[px + 2] = b8; }
            if (ma) { buf[px + 3] = a8; }
        }
    }
}

void webgl_bridge_clear(uint32_t handle, uint32_t mask) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    int force_opaque_def = (c->bound_draw_fbo == 0 && (c->attr_flags & WEBGL_ATTR_ALPHA) == 0);
    if (webgl_internal_is_angle_ctx(c)) {
        if (force_opaque_def && (mask & WEBGL_GL_COLOR_BUFFER_BIT) != 0) {
            c->gl.glClearColor(c->clear_r, c->clear_g, c->clear_b, 1.0f);
            c->gl.glColorMask(
                c->color_mask[0] ? 1u : 0u,
                c->color_mask[1] ? 1u : 0u,
                c->color_mask[2] ? 1u : 0u,
                1u
            );
            c->gl.glClear(mask);
            c->gl.glClearColor(c->clear_r, c->clear_g, c->clear_b, c->clear_a);
            c->gl.glColorMask(
                c->color_mask[0] ? 1u : 0u,
                c->color_mask[1] ? 1u : 0u,
                c->color_mask[2] ? 1u : 0u,
                c->color_mask[3] ? 1u : 0u
            );
        } else {
            c->gl.glClear(mask);
        }
        return;
    }
    if ((mask & WEBGL_GL_COLOR_BUFFER_BIT) == 0) {
        return;
    }
    if (c->bound_draw_fbo == 0) {
        sw_clear_rgba_target(c, c->sw_rgba, c->width, c->height, force_opaque_def);
        return;
    }
    SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_draw_fbo);
    if (!fb) {
        return;
    }
    for (uint32_t i = 0; i < 16u; i++) {
        uint32_t db = fb->draw_buffers[i];
        if (db >= WEBGL_GL_COLOR_ATTACHMENT0 && db <= WEBGL_GL_COLOR_ATTACHMENT15) {
            uint32_t ci = db - WEBGL_GL_COLOR_ATTACHMENT0;
            if (fb->color_attachments[ci] != 0 && !fb->color_is_rbo[ci]) {
                SwTexture *t = webgl_internal_sw_find_texture(c, fb->color_attachments[ci]);
                if (t && t->rgba) {
                    sw_clear_rgba_target(c, t->rgba, t->width, t->height, 0);
                }
            }
        }
    }
}

void webgl_bridge_enable(uint32_t handle, uint32_t cap) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (cap == WEBGL_GL_SCISSOR_TEST) {
        c->scissor_enabled = 1;
    } else if (cap == WEBGL_GL_RASTERIZER_DISCARD) {
        c->rasterizer_discard = 1;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glEnable(cap);
    }
}

void webgl_bridge_disable(uint32_t handle, uint32_t cap) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c) {
        return;
    }
    if (cap == WEBGL_GL_SCISSOR_TEST) {
        c->scissor_enabled = 0;
    } else if (cap == WEBGL_GL_RASTERIZER_DISCARD) {
        c->rasterizer_discard = 0;
    }
    if (webgl_internal_is_angle_ctx(c)) {
        c->gl.glDisable(cap);
    }
}

void webgl_bridge_blend_func(uint32_t handle, uint32_t sfactor, uint32_t dfactor) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glBlendFunc(sfactor, dfactor);
}

void webgl_bridge_depth_func(uint32_t handle, uint32_t func) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glDepthFunc(func);
}

void webgl_bridge_cull_face(uint32_t handle, uint32_t mode) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glCullFace(mode);
}

void webgl_bridge_front_face(uint32_t handle, uint32_t mode) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    c->gl.glFrontFace(mode);
}

void webgl_bridge_draw_arrays(uint32_t handle, uint32_t mode, int32_t first, int32_t count) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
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
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glDrawArraysInstancedANGLE) {
        c->gl.glDrawArraysInstancedANGLE(mode, first, count, instance_count);
    } else if (c->gl.glDrawArraysInstanced) {
        c->gl.glDrawArraysInstanced(mode, first, count, instance_count);
    } else if (c->gl.glDrawArraysInstancedANGLE) {
        c->gl.glDrawArraysInstancedANGLE(mode, first, count, instance_count);
    }
}

void webgl_bridge_draw_elements_instanced(
    uint32_t handle,
    uint32_t mode,
    int32_t  count,
    uint32_t index_type,
    uint64_t offset,
    int32_t  instance_count
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_is_angle_ctx(c)) {
        return;
    }
    const void *ptr = (const void *)(uintptr_t)offset;
    if (c->backend_kind == WEBGL_ACTIVE_ANGLE_GLES2 && c->gl.glDrawElementsInstancedANGLE) {
        c->gl.glDrawElementsInstancedANGLE(mode, count, index_type, ptr, instance_count);
    } else if (c->gl.glDrawElementsInstanced) {
        c->gl.glDrawElementsInstanced(mode, count, index_type, ptr, instance_count);
    } else if (c->gl.glDrawElementsInstancedANGLE) {
        c->gl.glDrawElementsInstancedANGLE(mode, count, index_type, ptr, instance_count);
    }
}

int32_t webgl_bridge_read_pixels_rgba(
    uint32_t     handle,
    int32_t      x,
    int32_t      y,
    int32_t      width,
    int32_t      height,
    WebGlBytesRw dst
) {
    BridgeCtx *c = webgl_internal_lookup_ctx(handle);
    if (!c || !webgl_internal_bytes_rw_valid(dst)) {
        return 0;
    }
    if (x < 0 || y < 0 || width <= 0 || height <= 0) {
        return 0;
    }
    size_t req_bytes = 0;
    if (!webgl_internal_calc_rgba_bytes((uint32_t)width, (uint32_t)height, &req_bytes)) {
        return 0;
    }
    if ((uint64_t)dst.len < (uint64_t)req_bytes) {
        return 0;
    }

    int force_opaque = (c->bound_read_fbo == 0 && (c->attr_flags & WEBGL_ATTR_ALPHA) == 0);
    if (webgl_internal_is_angle_ctx(c)) {
        if (c->bound_read_fbo == 0) {
            if ((int64_t)x > (int64_t)c->width || (int64_t)width > (int64_t)c->width - (int64_t)x ||
                (int64_t)y > (int64_t)c->height || (int64_t)height > (int64_t)c->height - (int64_t)y) {
                return 0;
            }
            webgl_internal_resolve_default_fbo(c);
        }
        c->gl.glFinish();
        c->gl.glReadPixels(x, y, width, height, WEBGL_GL_RGBA, WEBGL_GL_UNSIGNED_BYTE, dst.data);
        if (force_opaque) {
            for (size_t i = 3; i < req_bytes; i += 4) {
                dst.data[i] = 255u;
            }
        }
        return 1;
    }

    const uint8_t *src_rgba = NULL;
    uint32_t src_w = 0;
    uint32_t src_h = 0;
    if (c->bound_read_fbo == 0) {
        src_rgba = c->sw_rgba;
        src_w = c->width;
        src_h = c->height;
    } else {
        SwFbo *fb = webgl_internal_sw_find_fbo(c, c->bound_read_fbo);
        if (!fb) {
            return 0;
        }
        uint32_t ci = 0;
        if (fb->read_buffer >= WEBGL_GL_COLOR_ATTACHMENT0 &&
            fb->read_buffer <= WEBGL_GL_COLOR_ATTACHMENT15) {
            ci = fb->read_buffer - WEBGL_GL_COLOR_ATTACHMENT0;
        } else {
            return 0;
        }
        if (fb->color_attachments[ci] == 0) {
            return 0;
        }
        if (!fb->color_is_rbo[ci]) {
            SwTexture *t = webgl_internal_sw_find_texture(c, fb->color_attachments[ci]);
            if (!t) {
                return 0;
            }
            src_rgba = t->rgba;
            src_w = t->width;
            src_h = t->height;
        } else {
            SwRbo *r = webgl_internal_sw_find_rbo(c, fb->color_attachments[ci]);
            if (!r) {
                return 0;
            }
            src_w = r->width;
            src_h = r->height;
        }
    }

    if ((int64_t)x > (int64_t)src_w || (int64_t)width > (int64_t)src_w - (int64_t)x ||
        (int64_t)y > (int64_t)src_h || (int64_t)height > (int64_t)src_h - (int64_t)y) {
        return 0;
    }
    if (!src_rgba) {
        memset(dst.data, 0, req_bytes);
        if (force_opaque) {
            for (size_t i = 3; i < req_bytes; i += 4) {
                dst.data[i] = 255u;
            }
        }
        return 1;
    }

    size_t row_bytes = (size_t)width * 4u;
    for (int32_t row = 0; row < height; row++) {
        size_t src_off = ((size_t)(y + row) * (size_t)src_w + (size_t)x) * 4u;
        size_t dst_off = (size_t)row * row_bytes;
        memcpy(dst.data + dst_off, src_rgba + src_off, row_bytes);
    }
    if (force_opaque) {
        for (size_t i = 3; i < req_bytes; i += 4) {
            dst.data[i] = 255u;
        }
    }
    return 1;
}
