#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt"
           "../kiln-analysis/ranges.rkt" "../kiln-analysis/function-ranges.rkt")
  (define (r lo hi) (integer-range lo hi))
  (define (op name a b) (ir-primitive name (list a b)))
  (define fs
    (list (function-body 0 '(0) (invoke 1 (list (reference 0) (literal 2))))
          (function-body 1 '(0 1) (op 'integer-add (reference 0) (reference 1)))
          (function-body 2 '() (invoke 0 (list (literal 40))))))
  (define ds (hasheqv 0 (list (r 0 40)) 1 (list (r 0 40) (r 2 2)) 2 '()))
  (define p (analyze-function-ranges fs ds 8))
  (check-equal? (function-range-proof-results p)
                (hasheqv 0 (r 2 42) 1 (r 2 42) 2 (r 2 42)))
  (check-equal? (function-range-proof-parameters p) ds)
  (check-equal? (function-range-proof-width p) 8)
  (check-equal? (analyze-function-ranges (reverse fs) ds 8) p)
  (for ([x (in-range 0 41)])
    (define y (evaluate-function fs 0 (list x)))
    (check-true (<= 2 y 42)))
  (for ([bad (in-list
              (list (hash-remove ds 1)
                    (hash-set ds 1 (list (r 0 39) (r 2 2)))
                    (hash-set ds 1 (list (r 0 127) (r 2 2)))
                    (hash-set ds 0 (list (boolean-domain)))
                    (hash-set ds 0 (list (r 40 0)))
                    (hash-set ds 0 (list (r -129 40)))
                    (hash-set ds 2 (list (r 0 1)))))])
    (check-exn exn:fail:contract? (lambda () (analyze-function-ranges fs bad 8))))
  (define bool-fs
    (list (function-body 0 '(0)
            (branch (reference 0) (literal #t) (literal #f)))))
  (check-equal? (function-range-proof-results
                 (analyze-function-ranges bool-fs (hasheqv 0 (list (boolean-domain))) 8))
                (hasheqv 0 (boolean-domain)))
  (check-exn exn:fail:contract?
    (lambda () (analyze-function-ranges
                (list (function-body 0 '() (branch (literal #t) (literal 1) (literal 128))))
                (hasheqv 0 '()) 8))))
