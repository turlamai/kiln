#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/semantic.rkt"
           "../kiln-ir/nanopass-semantic.rkt"
           "../kiln-analysis/ranges.rkt"
           "../kiln-backend-llvm/emit.rkt")
  (define (op name a b) (ir-primitive name (list a b)))
  (define (fold root) (fold-admitted-constants root 8))
  (define sample (op 'integer-add (op 'integer-subtract (literal 50) (literal 10)) (literal 2)))
  (check-equal? (fold sample) (literal 42))
  (check-equal? (emit-pure-llvm (fold sample) 8) "define i8 @kiln_entry() {\nentry:\n  ret i8 42\n}\n")
  (check-equal? (fold (op 'integer-equal (literal 42) (literal 42))) (literal #t))
  (define binding (bind-one 0 sample (op 'integer-add (reference 0) (literal 1))))
  (check-equal? (fold binding) (bind-one 0 (literal 42) (op 'integer-add (reference 0) (literal 1))))
  (for* ([a (in-range -8 9)] [b (in-range -8 9)]
         [operation (in-list '(integer-add integer-subtract integer-equal))])
    (define root (op operation (literal a) (literal b)))
    (define optimized (fold root))
    (check-equal? (evaluate-semantic optimized) (evaluate-semantic root))
    (check-equal? (range-analysis-result (analyze-signed-integers optimized 8))
                  (range-analysis-result (analyze-signed-integers root 8))))
  (for ([root (in-list
                (list (op 'integer-add (literal 127) (literal 1))
                      (op 'integer-subtract
                          (op 'integer-add (literal 127) (literal 1)) (literal 1))
                      (op 'integer-add (literal #f) (literal 1))
                      (branch (literal #t) (literal 42) (literal 128))))])
    (check-exn exn:fail:contract? (lambda () (fold root))))
  (define conditional (branch (literal 0) sample (literal 0)))
  (check-equal? (fold conditional) (branch (literal 0) (literal 42) (literal 0)))
  (check-equal? (evaluate-semantic (fold conditional)) 42))
