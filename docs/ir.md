# Intermediate representation contract

Status: proposed design envelope. No serialized schema or public IR API is frozen.

## Three boundaries

1. **Semantic IR** records resolved binding IDs, module/phase identity, ordered evaluation, explicit value arity, tail position, source origin and primitive semantic identity. It is independent of machine types and board addresses.
2. **Resource IR** adds types/ranges, data layout, ownership/lifetimes, allocation effects, call graph, stack obligations, interrupt context and fault edges. Unknown facts are represented explicitly, never as zero costs.
3. **LLVM lowering IR** makes SSA values, sequencing, calling conventions, checked conversions, sections and runtime calls explicit before emitting LLVM IR. LLVM IR is an inspectable artifact, not the semantic source of truth.

## Verifier obligations

Every stage checks unique/resolved identifiers, scope and dominance, type/arity consistency, legal control-flow targets, use-before-initialization, reachable terminators, effect preservation and source provenance. Resource lowering additionally checks no escaping stack references, no illegal ISR calls, no unbounded required stack fact, and no hidden allocation under a no-allocation profile. LLVM lowering checks representable constants, explicit evaluation sequencing, ABI agreement, target triple/data layout, poison and undefined behavior obligations, alignment and justified optimization attributes. Run the LLVM verifier as well as Kiln-specific checks.

Each pass declares accepted IR version, preserved facts, invalidated analyses and required revalidation. An optimization must not retain stale range or alias facts after changing the graph. Version mismatch or malformed IR is an error before emitting usable output. Persisted IR is untrusted input with bounded lengths, recursion limits and reject-by-default unknown tags.

## Semantics and test strategy

Do not freeze SSA, binary encoding or a universal type system before experiments establish need. A small internal reference evaluator is a candidate oracle for the pure semantic IR, paired with desktop Racket. Property tests compare pre/post-pass observations; malformed fixtures prove verifier rejection. Native differential tests include side effects, integer boundaries, tail recursion and fault results. Retain minimized counterexamples as regression inputs.

Debug locations survive inlining, desugaring and optimization as origin chains. Deterministic IDs derive from normalized build inputs, not hash iteration order or machine paths. Any serialization proposal must specify schema version, canonical ordering, explicit target layout and resource limits, with golden and hostile-input vectors before adoption.

## Initial executable fragment

The internal `kiln-ir/semantic.rkt` defines a pure single-value fragment with exact integer/boolean literals, lexical binding IDs, conditional evaluation and three integer primitives. Its verifier checks shape, arity, unique IDs and scope; its host reference evaluator preserves exact integers and Racket truth. This is not a complete type/effect verifier, frontend lowering, Nanopass integration or target admission. The permanent fixtures in `kiln-test/semantic-test.rkt` include desktop Racket oracles and malformed inputs. No public representation is frozen.

The internal expression lowering adapter in `kiln-frontend/lower.rkt` accepts a narrow subset of fully expanded phase-zero expressions. It matches official kernel/primitive bindings, allocates lexical IDs and retains per-node source origins. Unsupported forms fail with syntax errors. It does not yet lower complete modules or establish runtime initialization/effects; its integer primitive subset requires downstream domain proof before native emission. Fixtures in `kiln-test/lowering-test.rkt` compare host observations and reject unsupported inputs.

The initial `kiln-analysis/ranges.rkt` analysis conservatively checks every expression against an explicit signed width (2–64 bits), retaining exact host bounds, distinguishing booleans, checking integer operands, and joining same-kind branches. Overflow, unknown/mixed representations and unsupported domains block the analysis; unreachable branches are not pruned. Its immutable per-node facts are internal evidence for a future lowering pass, not full Resource IR or target admission. `kiln-test/range-test.rkt` exercises signed boundaries, rejection cases, lexical ranges and an arithmetic differential corpus.

The first host-only LLVM text emitter, `kiln-backend-llvm/emit.rkt`, recomputes range facts before emitting one closed pure expression as `kiln_entry`. It uses integer SSA operations, boolean `i1`, explicit control-flow branches and phi predecessors, and preserves the truth of integer zero. No overflow flags, target layout or ABI commitments are made. Text fixtures do not replace LLVM verification and native differential execution, which remain required next gates.

The Ubuntu foundation job now requires the host differential command `racket kiln-tools/native-differential.rkt opt-20 clang-20`. It checks LLVM verification (including a malformed-IR negative control), then compiles and executes the generated LLVM at O0/O2 against a small independent C comparison harness and desktop Racket expectations. LLVM 20 major selection is not a fully pinned toolchain; exact version output is retained in CI. This is host-only feasibility, not MCU or target ABI evidence. The C harness is testing infrastructure only, never a C backend.
