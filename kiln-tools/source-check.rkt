#lang racket/base
(require racket/port "source-driver.rkt"
         "../kiln-frontend/module-lower.rkt"
         "../kiln-analysis/resource-report.rkt")
(provide source-check-capabilities check-trusted-source)
;; Experimental envelope. No untrusted-source sandbox. Do not return exception
;; text or guessed diagnostic categories: messages may contain host paths.
(define (source-check-capabilities)
  (hasheq 'schema_version 1 'status "ok" 'operation "capabilities"
          'maturity "experimental"
          'operations '("capabilities" "check")
          'source_trust "trusted-only"
          'hardware_operations #f
          'writes_artifacts #f
          'semantic_resources #t
          'native_stack_evidence #f
          'integer_width (hasheq 'minimum 2 'maximum 64)))
(define (failure status code)
  (hasheq 'schema_version 1 'operation "check" 'status status
          'diagnostics (list (hasheq 'code code 'severity "error"))))
(define (check-trusted-source path #:entry [entry 'main] #:width [width 32])
  (cond
    [(not (and (path-string? path) (symbol? entry)
               (exact-integer? width) (<= 2 width 64)))
     (failure "invalid_request" "KILN_INVALID_REQUEST")]
    [else
     (with-handlers ([exn:fail:filesystem? (lambda (_) (failure "failed" "KILN_SOURCE_IO"))]
                     [exn:fail:syntax? (lambda (_) (failure "rejected" "KILN_SOURCE_SYNTAX"))]
                     ;; Existing contracts and internal errors are not yet typed
                     ;; separately. Fail closed rather than guessing rejection.
                     [exn:fail? (lambda (_) (failure "failed" "KILN_COMPILATION_FAILED"))])
       (parameterize ([current-output-port (open-output-nowhere)]
                      [current-error-port (open-output-nowhere)])
         (define compiled (compile-trusted-source path #:entry entry #:width width))
         (define report
           (analyze-semantic-resources
            (lowered-module-functions (source-compilation-lowered compiled))
            (source-compilation-entry compiled)))
         (hasheq 'schema_version 1 'operation "check" 'status "ok"
                 'entry (symbol->string entry) 'width width
                 'resources (hasheq 'scope "semantic-call-graph"
                                   'entry_id (semantic-resource-report-entry report)
                                   'reachable_ids (semantic-resource-report-reachable report)
                                   'unreachable_ids (semantic-resource-report-unreachable report)
                                   'maximum_active_functions (semantic-resource-report-depth report)
                                   'witness_ids (semantic-resource-report-witness report)
                                   'native_stack_bytes 'null
                                   'flash_bytes 'null
                                   'ram_bytes 'null)
                 'diagnostics '())))]))
