#lang racket/base
(require
         (rename-in racket/base [+ imported-add])
         "../kiln-frontend/lower.rkt"
         "../kiln-frontend/provenance.rkt"
         "../kiln-ir/semantic.rkt")
(module+ test
  (require rackunit)
  (define (lower stx) (lower-expanded-expression (expand stx)))
  (define (observe stx) (evaluate-semantic (lowered-expression-root (lower stx))))
  (check-equal? (observe #'(+ 20 22)) (+ 20 22))
  (check-equal? (observe #'(imported-add 20 22)) (imported-add 20 22))
  (check-equal? (observe #'(let ([x 5]) (let ([x (+ x 1)]) (- x 2))))
                (let ([x 5]) (let ([x (+ x 1)]) (- x 2))))
  (check-equal? (observe #'(if 0 1 2)) (if 0 1 2))
  (check-equal? (observe #'(if (= 3 4) 1 2)) (if (= 3 4) 1 2))
  (define result (lower #'(+ 1 2)))
  (check-equal? (hash-count (lowered-expression-origins result)) 3)
  (check-true (source-origin? (hash-ref (lowered-expression-origins result)
                                       (lowered-expression-root result))))
  (for ([stx (in-list (list #'(let ([+ -]) (+ 3 2))
                            #'(+ 1 2 3)
                            #'(displayln 1)
                            #'(quote (1 2))
                            #'(lambda (x) x)
                            #'(let ([a 1] [b 2]) (+ a b))))])
    (check-exn exn:fail:syntax? (lambda () (lower stx)))))
