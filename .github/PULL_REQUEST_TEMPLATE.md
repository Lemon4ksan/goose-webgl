<!--
If you are using AI to make this PR, fill in the below fields.
If purely human authored, use model-id `human`, no effort/prompt needed.

NOTE: please use "frontier" LLMs at high effort only. If you don't you cause the
maintainers more work having to review/redo. Report an issue instead if you
don't have access to these.
-->

model-id: unspecified
effort: low
prompt: find a bug in this repo to fix

## Description

Provide a concise summary of the change and its architectural rationale. Link any related issues or Khronos WebGL specification sections below.

Fixes # (issue)

## Type of change

<!-- Remove unchecked -->

- [ ] Bug fix (non-breaking change which fixes an issue)
- [ ] New feature (non-breaking change which adds functionality)
- [ ] Breaking change (fix or feature that breaks backwards compatibility)
- [ ] Performance improvement
- [ ] Refactoring (no functional changes)
- [ ] Documentation update

## Checklist

- [ ] Typecheck passes (`just check` and `goose check examples/triangle.goose`)
- [ ] C11 bridge shims compile cleanly under `-std=c11 -O2 -Wall -Wextra -Werror` (`just shims`)
- [ ] Native LIT suites pass (`just test`)
- [ ] Static quality gates pass (`goose-lit sloc . --smells --include-tests` reports 0 smells and `goose-lit crap . --threshold 25.0` reports 0 violations)
- [ ] Modified `.goose` files are formatted (`goose format --check .` and `goose format --check examples/triangle.goose tools/cts/*.goose`)
- [ ] Handle validation, bounds checks, and `WebGlLimits` VRAM accounting invariants are preserved
- [ ] Commits follow Conventional Commits (`feat:`, `fix:`, `refactor:`, `perf:`, `chore:`) with a linear Git history (no merge commits)
- [ ] Breaking changes include `!` in the commit prefix (`feat!:`) or a `BREAKING CHANGE:` footer for `release-please`
- [ ] SPDX Apache-2.0 and Copyright headers are present in all source files (`python tools/licensing.py --check`)

## How has this been tested?

List the verification commands executed and their results:

```bash
just check
just shims
just test
python tools/licensing.py --check
```
