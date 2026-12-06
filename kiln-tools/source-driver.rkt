#lang racket/base
(require "../kiln-frontend/expand.rkt" "../kiln-frontend/module-lower.rkt"
         "../kiln-analysis/closed-ranges.rkt" "../kiln-analysis/function-ranges.rkt"
         "../kiln-backend-llvm/functions.rkt")
(provide (struct-out source-compilation) compile-trusted-source)
(struct source-compilation (llvm entry proof lowered) #:transparent)
;; Trusted sources only: official expansion can execute arbitrary host code.
;; Entry selection by name is a user-interface boundary, not call resolution.
(define (compile-trusted-source path #:entry [name 'main] #:width [width 32])
  (unless (symbol? name) (raise-argument-error 'compile-trusted-source "symbol?" name))
  (define lowered (lower-expanded-module (expansion-result-syntax (expand-trusted-module path))))
  (define matches (filter (lambda (pair) (eq? (syntax-e (car pair)) name))
                          (lowered-module-names lowered)))
  (unless (= (length matches) 1)
    (raise-arguments-error 'compile-trusted-source "missing or ambiguous entry" "name" name))
  (define entry (cdar matches))
  (define closed (infer-closed-ranges (lowered-module-functions lowered) entry width))
  (define proof (closed-range-proof-proof closed))
  (source-compilation
   (emit-function-module-llvm (closed-range-proof-functions closed)
                              (function-range-proof-parameters proof) width entry)
   entry proof lowered))
