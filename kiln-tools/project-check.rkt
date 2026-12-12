#lang racket/base
(require json racket/file "source-check.rkt")
(provide check-project call-with-project)
;; v1 scaffolds admit only the fixed relative source path. Do not interpret
;; arbitrary paths or silently ignore unsupported manifest fields.
(define (call-with-project directory operation action)
  (define (fail status code)
    (hasheq 'schema_version 1 'operation operation 'status status
            'diagnostics (list (hasheq 'code code 'severity "error"))))
  (cond
    [(not (path-string? directory))
     (fail "invalid_request" "KILN_INVALID_REQUEST")]
    [else
     (with-handlers ([exn:fail:filesystem? (lambda (_) (fail "failed" "KILN_PROJECT_IO"))]
                     [exn:fail:read? (lambda (_) (fail "rejected" "KILN_MANIFEST_INVALID"))]
                     [exn:fail? (lambda (_) (fail "failed" "KILN_PROJECT_CHECK_FAILED"))])
       (define dir (path->complete-path directory))
       (define manifest
         (call-with-input-file (build-path dir "kiln.json")
           (lambda (in)
             (define value (read-json in))
             (unless (eof-object? (read-json in))
               (raise (exn:fail:read "trailing JSON value" (current-continuation-marks) '())))
             value)))
       (cond
         [(not (and (hash? manifest)
                    (= (hash-count manifest) 5)
                    (equal? (hash-ref manifest 'schema_version #f) 1)
                    (equal? (hash-ref manifest 'source #f) "main.rkt")
                    (equal? (hash-ref manifest 'target #f) "unconfigured")
                    (let ([entry (hash-ref manifest 'entry #f)])
                      (and (string? entry)
                           (regexp-match? #px"^[A-Za-z_][A-Za-z0-9_-]*$" entry)))
                    (let ([width (hash-ref manifest 'integer_width #f)])
                      (and (exact-integer? width) (<= 2 width 64)))))
          (fail "rejected" "KILN_MANIFEST_INVALID")]
         [else
          (action (build-path dir "main.rkt")
                  (string->symbol (hash-ref manifest 'entry))
                  (hash-ref manifest 'integer_width))]))]))
(define (check-project directory)
  (call-with-project directory "check-project"
    (lambda (source entry width)
      (hash-set (check-trusted-source source #:entry entry #:width width)
                'operation "check-project"))))
