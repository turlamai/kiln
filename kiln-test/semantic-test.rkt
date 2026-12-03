#lang racket/base
(require "../kiln-ir/semantic.rkt")
(module+ test
  (require rackunit)
  (define (lit n) (literal n))
  (define (add a b) (ir-primitive 'integer-add (list a b)))
  (check-equal? (evaluate-semantic (branch (lit 0) (lit 7) (lit 9)))
                (if 0 7 9))
  (check-equal? (evaluate-semantic (branch (lit #f) (lit 7) (lit 9)))
                (if #f 7 9))
  (check-equal? (evaluate-semantic
                 (bind-one 0 (lit 12)
                   (bind-one 1 (add (reference 0) (lit 3))
                     (add (reference 0) (reference 1)))))
                (let* ([a 12] [b (+ a 3)]) (+ a b)))
  (define large (expt 2 100))
  (check-equal? (evaluate-semantic (add (lit large) (lit 1))) (+ large 1))
  (check-equal? (evaluate-semantic
                 (ir-primitive 'integer-subtract (list (lit 2) (lit 7)))) (- 2 7))
  (check-equal? (evaluate-semantic
                 (ir-primitive 'integer-equal (list (lit 2) (lit 2)))) (= 2 2))
  (check-equal? (evaluate-semantic
                 (branch (lit #t) (lit 5) (add (lit #f) (lit 1)))) 5)
  (for ([node (in-list
               (list (reference 0)
                     (bind-one 0 (reference 0) (lit 1))
                     (bind-one 0 (lit 1) (bind-one 0 (lit 2) (reference 0)))
                     (bind-one -1 (lit 1) (lit 2))
                     (literal 1.0)
                     (ir-primitive 'unknown (list (lit 1) (lit 2)))
                     (ir-primitive 'integer-add (list (lit 1)))
                     'unknown))])
    (check-exn exn:fail:contract? (lambda () (verify-semantic node))))
  (check-exn exn:fail:contract?
             (lambda () (evaluate-semantic (add (lit #t) (lit 1))))))
