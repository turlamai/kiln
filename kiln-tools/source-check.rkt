#lang racket/base
(require racket/port "source-driver.rkt")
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
         (compile-trusted-source path #:entry entry #:width width)
         (hasheq 'schema_version 1 'operation "check" 'status "ok"
                 'entry (symbol->string entry) 'width width
                 'diagnostics '())))]))
