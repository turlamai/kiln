#lang racket/base
(require json racket/match "elf-report.rkt" "../kiln-analysis/elf-resources.rkt")
(provide run-elf-report-cli)
(define (number-arg s)
  (cond [(regexp-match? #px"^0[xX][0-9a-fA-F]+$" s)
         (string->number (substring s 2) 16)]
        [(regexp-match? #px"^[0-9]+$" s) (string->number s)]
        [else #f]))
(define (regions-from args)
  (match args
    ['() '()]
    [(list* name start size rest)
     (define a (number-arg start))
     (define n (number-arg size))
     (define tail (regions-from rest))
     (and (regexp-match? #px"^[A-Za-z_][A-Za-z0-9_-]*$" name)
          a n (positive? n) tail
          (cons (memory-region (string->symbol name) a n) tail))]
    [_ #f]))
(define (run-elf-report-cli argv)
  (define result
    (match (vector->list argv)
      [(list "capabilities") (elf-report-capabilities)]
      [(list* "elf-resources" path args)
       (report-elf-resources path (regions-from args))]
      [_ (hasheq 'schema_version 1 'operation "request" 'status "invalid_request"
                 'diagnostics (list (hasheq 'code "KILN_INVALID_REQUEST" 'severity "error")))]))
  (write-json result)
  (newline)
  (cond [(equal? (hash-ref result 'status) "ok") 0]
        [(equal? (hash-ref result 'status) "invalid_request") 2]
        [else 1]))
(module+ main (exit (run-elf-report-cli (current-command-line-arguments))))
