#lang racket/base
(require racket/path racket/port)
(provide (struct-out expansion-result)
         expand-trusted-module
         binding-at-phase)

;; Internal, in-process API for trusted source only. Reading and expansion
;; can execute arbitrary host code. The caller must establish OS isolation
;; before accepting untrusted source; a namespace is not a security sandbox.
;; Keep syntax objects, not datums: scopes and origins must survive lowering.
(struct expansion-result (syntax explicit-imports) #:transparent)

(define (binding-at-phase id [phase 0])
  (unless (identifier? id)
    (raise-argument-error 'binding-at-phase "identifier?" id))
  (identifier-binding id phase))

(define (expand-trusted-module source)
  (define path (path->complete-path source))
  (parameterize ([current-namespace (make-base-namespace)]
                 [current-load-relative-directory (path-only path)]
                 [read-accept-reader #t]
                 [read-accept-lang #t])
    (define input
      (call-with-input-file path
        (lambda (in)
          (port-count-lines! in)
          (define stx (read-syntax path in))
          (when (eof-object? stx)
            (raise-user-error 'expand-trusted-module "empty module: ~a" path))
          (unless (eof-object? (read-syntax path in))
            (raise-user-error 'expand-trusted-module "expected exactly one module: ~a" path))
          stx)))
    (syntax-case input ()
      [(head . rest)
       (unless (eq? (syntax-e #'head) 'module)
         (raise-syntax-error 'expand-trusted-module "expected a module" input))]
      [_ (raise-syntax-error 'expand-trusted-module "expected a module" input)])
    (define expanded (expand input))
    (define compiled (compile expanded))
    ;; Explicit imports are grouped by phase. They do not represent a
    ;; transitive initialization graph or a target compatibility decision.
    (expansion-result expanded (module-compiled-imports compiled))))
