# Implementation handoff

## Current bounded outcome

M0 is complete with [foundation evidence](https://github.com/turlamai/kiln/issues/4). M1 is establishing and testing feasibility under the owner-approved LLVM native AOT direction of 2026-12-02. No compiler, runtime, hardware support or production-readiness claim is authorized by a green documentation check. GitHub Issues and milestones own task state; the [roadmap](roadmap.md) owns phase exits.

Architecture migration starts at `4bf4c7b02b924ebd53aa7ea5f79005a23bc4ee54`, branch `architecture/llvm-native-aot`. Policy revision actually reread: `3b5249e27bba9d021c9ede189e89351b35cd186f`. [ADR 0005](adr/0005-llvm-native-aot.md) is the effective backend decision; #5–#8 own remaining evidence.

Accepted policy: default `racket/base` plus ordinary `require`; judge actual semantics/effects/resources, with neither full base nor full `racket` coverage as a goal. The host retains full Racket tooling. Accepted reference scenario: low-voltage ADC/PWM/CAN evaluation node with fault/reset recovery; no motor control or hazardous load. Budgets, exact board selection, toolchain/SDK pins and ABI layouts remain proposed.

Canonical additions: [reference-product brief](reference-product.md), [compatibility assessment](compatibility-assessment.md) and [evidence contract](evidence-contract.md). The case matrix remains unqualified. Initial internal trusted-source expansion and phase-import fixtures exist; CI evidence is tracked in #6. An internal pure semantic fragment and host oracle are submitted in #7; CI evidence remains separate. No complete compiler pass, runtime, schema validator or hardware experiment has been implemented.

## Next bounded slice

Continue target review in [#5](https://github.com/turlamai/kiln/issues/5): review the proposed budgets, establish exact board possession/revision and pin/peripheral constraints, and complete the target/toolchain/license decision dossier without claiming measurements. F446RE and F767ZI are comparison candidates; the provisional F446RE preference is not board selection.

Use [#6](https://github.com/turlamai/kiln/issues/6) and [#7](https://github.com/turlamai/kiln/issues/7) to review the planned host/target phase cases, missing graph/provenance obligations and evidence field rules. Extend the initial official expansion/phase fixtures to imported macros, transitive initialization and provenance; complete Nanopass fit review in #6 and adapt the internal semantic fragment after evidence; in #7 exercise semantic/resource verifiers and pinned LLVM lowering with independent positive and rejection oracles. Retain regression tests. Manifest/FFI and fault contracts stay in their canonical owners. The existing documentation gates do not establish compiler correctness. No hardware purchase, release or measurement is implied.

At the start, inspect git status and worktrees, update a clean branch with `git pull --rebase`, re-read AGENTS, current policies and the assigned issue. Record starting SHA, policy SHA, exact scope and active-writer declaration in the issue. Use an isolated worktree for simultaneous same-machine sessions. Preserve others' work. Finish with focused evidence, updated canonical contracts, commit/push and a single next handoff; watch affected CI until green.

## Bootstrap verification boundary

The executable suite checks the documentation foundation. Planned semantic, ABI, hardware, reproducibility and release checks remain unrun. A later agent must not reinterpret the present CI badge or package install as target validation. Main protection requires the stable aggregate `Foundation gate`; no independent reviewer is fabricated for a sole-maintainer repository.
