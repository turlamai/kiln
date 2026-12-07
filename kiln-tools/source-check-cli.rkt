#lang racket/base
(require json racket/match "source-check.rkt")
(provide run-source-check-cli)
;; One JSON envelope on stdout; exit status returned to callers.
(define (run-source-check-cli argv)
  (define result
    (match (vector->list argv)
      [(list "capabilities") (source-check-capabilities)]
      [(list "check" path) (check-trusted-source path)]
      [(list "check" path entry width)
       (check-trusted-source path #:entry (string->symbol entry)
                             #:width (string->number width))]
      [_ (hasheq 'schema_version 1 'operation "request"
                 'status "invalid_request"
                 'diagnostics (list (hasheq 'code "KILN_INVALID_REQUEST" 'severity "error")))]))
  (write-json result)
  (newline)
  (cond [(equal? (hash-ref result 'status) "ok") 0]
        [(equal? (hash-ref result 'status) "invalid_request") 2]
        [else 1]))
(module+ main (exit (run-source-check-cli (current-command-line-arguments))))
