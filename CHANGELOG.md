# Changelog

## Unreleased

- Add an internal pure semantic IR fragment, scope/arity verifier, host reference evaluator and positive/rejection fixtures; no target admission or frozen encoding.

- Add internal trusted-module expansion using official Racket APIs, retain syntax objects and explicit phase imports, and add binding/phase and malformed-input regression fixtures. No target admission or isolation guarantee.

- Supersede the native-C backend direction with LLVM native AOT, verified semantic/resource IR, a modular runtime and C ABI integration. Authorize permanent M1 feasibility regression tests; no compiler or hardware implementation is claimed.

- Confirm `racket/base` as the default source entry with ordinary imports; determine compatibility by actual semantics and resource constraints without pursuing full base or full `racket` coverage.
- Advance M1 through a reference-product brief, two-board comparison, compatibility assessment procedure and proposed evidence contract. No experiments, compiler or runtime are implemented by this framework slice.
- Establish the architecture foundation: Racket ecosystem contract, verified native-C pipeline direction, runtime/hardware boundaries, requirements, risk register and stage-gated roadmap.
- Add bilingual entry and getting-started paths, governance, security and contribution policy, ADRs, documentation package and three-host foundation checks.
- No MCU compiler, runtime, supported board or firmware release is implemented.
