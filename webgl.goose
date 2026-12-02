// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// goose-webgl - Sandboxed WebGL 1.0/2.0 runtime for Goose backed dynamically
// by ANGLE (EGL + OpenGL ES 3.0/2.0) with an automatic deterministic software
// fallback for headless CI and environments without ANGLE shared libraries.
namespace webgl;

import std;

import gl.constants;
import gl.state;
import gl.context;
import gl.pipeline_queries;
import gl.textures_fbo;
import gl.webgl2;
import gl.extensions;
