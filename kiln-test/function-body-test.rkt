#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/function-body.rkt" "../kiln-ir/semantic.rkt"
           "../kiln-analysis/call-graph.rkt")
  (define (op name a b) (ir-primitive name (list a b)))
  (define fs
    (list (function-body 0 '(0) (invoke 1 (list (reference 0) (literal 2))))
          (function-body 1 '(0 1) (op 'integer-add (reference 0) (reference 1)))
          (function-body 2 '() (branch (literal 0) (invoke 0 (list (literal 40))) (literal #f)))
          (function-body 3 '(0) (bind-one 1 (reference 0) (reference 1)))))
  (check-equal? (call-graph-depths (verify-functions fs)) (hasheqv 0 2 1 1 2 3 3 1))
  (check-equal? (evaluate-function fs 0 '(40)) 42)
  (check-equal? (evaluate-function fs 2 '()) 42)
  (check-equal? (evaluate-function fs 3 '(#f)) #f)
  (check-equal? (evaluate-function fs 0 (list (expt 2 80))) (+ (expt 2 80) 2))
  (for ([bad (in-list
             (list (list (function-body 0 '(0 0) (literal 1)))
                   (list (function-body 0 '() (reference 0)))
                   (list (function-body 0 '() (bind-one 0 (reference 0) (literal 1))))
                   (list (function-body 0 '() (invoke 1 '())))
                   (list (function-body 0 '() (invoke 0 '())))
                   (list (function-body 0 '() (invoke 1 '())) (function-body 1 '(0) (reference 0)))
                   (list (function-body 0 '() (invoke 1 '())) (function-body 1 '() (invoke 0 '())))
                   (list (function-body 0 '() (literal 1)) (function-body 0 '() (literal 2)))))])
    (check-exn exn:fail:contract? (lambda () (verify-functions bad))))
  (check-exn exn:fail:contract? (lambda () (evaluate-function fs 0 '())))
  (check-exn exn:fail:contract? (lambda () (evaluate-function fs 0 '(#f)))))
