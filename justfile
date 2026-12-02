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
