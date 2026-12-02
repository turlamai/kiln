# ADR 0005: LLVM native AOT

Status: Accepted

Date: 2026-12-02

## Context

Kiln targets professional resource-constrained embedded development. The owner prioritizes durable architecture over interim delivery. This decision supersedes [ADR 0002](0002-native-c-pipeline.md).

## Decision

Use official Racket expansion, binding-aware semantic IR, resource-aware IR and verified LLVM lowering. The compiler is written in Racket; Nanopass is the preferred pass framework pending license, dependency and fit evidence. Emit LLVM IR and native objects using a pinned LLVM toolchain and LLD. Preserve Racket semantics, explicit target layout, calling conventions, effects, source origins and resource obligations. Undefined behavior, poison, overflow flags, alignment, atomics, volatile access and tail-call lowering require explicit proof or rejection.

A unified modular runtime is selected by capability: static storage and bounded stack first, with region allocation and GC only after separate evidence. C ABI interoperability and necessary C/assembly drivers/runtime are retained, not a source translation backend. M1 executable feasibility work is authorized; tests become permanent regression evidence.

## Alternatives

Do not implement a transitional C transpiler, a VM, a custom machine-code generator or MLIR in the initial platform. Reuse existing LLVM infrastructure rather than duplicating target code generation.

## Consequences

Pin and verify LLVM tools, target triple, data layout, ABI, object and debug output. Compare native host and target behavior against independent desktop Racket and semantic oracles. Native code does not imply real-time or safety qualification. Board, dependency versions, runtime layouts and Nanopass adoption remain subject to evidence.
