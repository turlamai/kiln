#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt"
           "../kiln-analysis/resource-report.rkt")
  (define fs
    (list (function-body 0 '() (branch (literal #t) (invoke 1 '()) (invoke 2 '())))
          (function-body 1 '() (invoke 3 '()))
          (function-body 2 '() (literal 42))
          (function-body 3 '() (literal 1))
          (function-body 9 '() (literal 0))))
  (define r (analyze-semantic-resources fs 0))
  (check-equal? (semantic-resource-report-reachable r) '(0 1 2 3))
  (check-equal? (semantic-resource-report-unreachable r) '(9))
  (check-equal? (semantic-resource-report-depth r) 3)
  (check-equal? (semantic-resource-report-witness r) '(0 1 3))
  (check-equal? (analyze-semantic-resources (reverse fs) 0) r)
  (define weights (hasheqv 0 8 1 4 2 32 3 4))
  (define s (analyze-assumed-stack fs 0 weights 40))
  (check-equal? (assumed-stack-report-bytes s) 40)
  (check-equal? (assumed-stack-report-witness s) '(0 2))
  (check-true (assumed-stack-report-within-budget? s))
  (check-false (assumed-stack-report-within-budget? (analyze-assumed-stack fs 0 weights 39)))
  (check-exn exn:fail:contract? (lambda () (analyze-assumed-stack fs 0 (hash-remove weights 3) 40)))
  (check-exn exn:fail:contract? (lambda () (analyze-assumed-stack fs 0 (hash-set weights 9 0) 40)))
  (check-exn exn:fail:contract? (lambda () (analyze-assumed-stack fs 0 (hash-set weights 2 -1) 40)))
  (check-exn exn:fail:contract? (lambda () (analyze-assumed-stack fs 0 weights -1)))
  (check-exn exn:fail:contract? (lambda () (analyze-semantic-resources fs 99)))
  (check-exn exn:fail:contract?
    (lambda () (analyze-semantic-resources
                (cons (function-body 10 '() (invoke 10 '())) fs) 0)))
  (define tie (analyze-assumed-stack fs 0 (hasheqv 0 0 1 0 2 0 3 0) 0))
  (check-equal? (assumed-stack-report-witness tie) '(0 1 3)))
