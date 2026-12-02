# Task runner recipes for goose-webgl

set windows-shell := ["powershell.exe", "-NoLogo", "-ExecutionPolicy", "Bypass", "-Command"]

# List available recipes
default:
    @just --list

# Typecheck package and test suites
check:
    goose check webgl.goose
    goose-lit check .

# Run LIT test suites
test pattern="tests":
    goose-lit "{{ pattern }}"

# Run static smell and SLOC analysis
sloc:
    goose-lit sloc . --smells

# Run static G-CRAP complexity radar
crap target="." threshold="25.0":
    goose-lit crap "{{ target }}" --threshold {{ threshold }}

# Format all Goose source files
fmt:
    goose format .

# Verify Goose formatting without modifying files
fmt-check:
    goose format --check .
    goose format --check examples/triangle.goose tools/cts/webgl_report.goose tools/cts/webgl_cts_host.goose

# Verify Apache-2.0 SPDX license headers
license-check:
    python tools/licensing.py --check

# Build and run the standalone offscreen WebGL 2.0 triangle example
[unix]
example:
    mkdir -p bin
    goose build --cc gcc -O2 -o bin/triangle examples/triangle.goose
    ./bin/triangle

[windows]
example:
    New-Item -ItemType Directory -Force bin | Out-Null
    goose build --cc gcc -O2 -o bin/triangle.exe examples/triangle.goose
    .\bin\triangle.exe

# Compile all C11 bridge shims with strict warning flags
[unix]
shims:
    for f in shim/angle_bridge.c shim/bridge_pipeline_queries.c shim/bridge_textures_fbo.c shim/bridge_webgl2.c shim/bridge_extensions.c; do \
        gcc -std=c11 -O2 -Wall -Wextra -Werror -c "$f" -o /tmp/goose_webgl_shim.o; \
    done
    rm -f /tmp/goose_webgl_shim.o

[windows]
shims:
    foreach ($f in @('shim/angle_bridge.c','shim/bridge_pipeline_queries.c','shim/bridge_textures_fbo.c','shim/bridge_webgl2.c','shim/bridge_extensions.c')) { gcc -std=c11 -O2 -Wall -Wextra -Werror -c $f -o "$env:TEMP\goose_webgl_shim.o"; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }
    Remove-Item -Force -ErrorAction SilentlyContinue "$env:TEMP\goose_webgl_shim.o"

# Build and run the webglreport-style WebGL 1.0/2.0 capability stand
[unix]
report lib_dir="vendor/angle":
    mkdir -p bin
    goose build --cc gcc -o bin/webgl_report tools/cts/webgl_report.goose
    ./bin/webgl_report "{{ lib_dir }}"

[windows]
report lib_dir="vendor/angle":
    New-Item -ItemType Directory -Force bin | Out-Null
    goose build --cc gcc -o bin/webgl_report.exe tools/cts/webgl_report.goose
    .\bin\webgl_report.exe "{{ lib_dir }}"

# Run real Khronos WebGL 1.0 & 2.0 Conformance Test Suite tests
[unix]
cts pattern="":
    js=$(command -v node || command -v bun); \
    if [ -n "{{ pattern }}" ]; then "$js" tools/cts/run_khronos_cts.mjs --filter "{{ pattern }}"; else "$js" tools/cts/run_khronos_cts.mjs; fi

[windows]
cts pattern="":
    $js = if (Get-Command node -ErrorAction SilentlyContinue) { 'node' } else { 'bun' }; if ("{{ pattern }}" -ne "") { & $js tools/cts/run_khronos_cts.mjs --filter "{{ pattern }}" } else { & $js tools/cts/run_khronos_cts.mjs }

# Run WebGL 1.0 Khronos CTS subset
[unix]
cts-webgl1:
    js=$(command -v node || command -v bun); "$js" tools/cts/run_khronos_cts.mjs --webgl1

[windows]
cts-webgl1:
    $js = if (Get-Command node -ErrorAction SilentlyContinue) { 'node' } else { 'bun' }; & $js tools/cts/run_khronos_cts.mjs --webgl1

# Run WebGL 2.0 Khronos CTS subset
[unix]
cts-webgl2:
    js=$(command -v node || command -v bun); "$js" tools/cts/run_khronos_cts.mjs --webgl2

[windows]
cts-webgl2:
    $js = if (Get-Command node -ErrorAction SilentlyContinue) { 'node' } else { 'bun' }; & $js tools/cts/run_khronos_cts.mjs --webgl2
