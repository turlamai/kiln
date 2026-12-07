# Experimental source check

[简体中文](source-check.zh-CN.md)

From the repository root, with the documented Racket dependencies installed:

```sh
racket kiln-tools/source-check-cli.rkt capabilities
racket kiln-tools/source-check-cli.rkt check main.rkt
racket kiln-tools/source-check-cli.rkt check main.rkt main 32
```

Use a trusted ordinary Racket source containing a zero-argument entry, e.g. `#lang racket/base` followed by `(define (main) (+ 40 2))`. The check runs the existing source compiler without writing an LLVM artifact. Official expansion can execute arbitrary host code; this is NOT a sandbox or a safe interface for untrusted uploads. Trusted expansion may have side effects. The CLI does not invoke hardware.

The experimental JSON envelope has schema_version 1, operation and status. Exit 0 means ok, 2 invalid_request, 1 failed or rejected. Diagnostic codes currently distinguish invalid requests, filesystem failures, syntax failures and generic compilation failures; generic failures do not imply unsupported semantics. No precise source positions or stable public compatibility guarantee yet. Compiler output is suppressed for the current Racket ports; arbitrary trusted code can bypass those ports. No hardware or firmware validation is implied.

Successful checks include `resources` with semantic entry ID, reachable/unreachable IDs, maximum active function count and witness IDs. This is the verified syntactic call graph, not machine stack depth. Native stack, flash and RAM byte counts are JSON null until actual target evidence is available. IDs are compilation-local, not stable external identifiers.
