#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt"
           "../kiln-analysis/ranges.rkt" "../kiln-backend-llvm/functions.rkt")
  (define fs (list (function-body 0 '() (invoke 1 (list (literal 40) (literal 2))))
                   (function-body 1 '(0 1)
                     (ir-primitive 'integer-add (list (reference 0) (reference 1))))))
  (define ds (hasheqv 0 '() 1 (list (integer-range 0 40) (integer-range 2 2))))
  (define ir (emit-function-module-llvm fs ds 32 0))
  (check-equal? ir
    (string-append
     "define internal i32 @kiln_fn_0() nounwind {\nentry:\n  %v0 = call i32 @kiln_fn_1(i32 40, i32 2)\n  ret i32 %v0\n}\n\n"
     "define internal i32 @kiln_fn_1(i32 %p0, i32 %p1) nounwind {\nentry:\n  %v0 = add i32 %p0, %p1\n  ret i32 %v0\n}\n\n"
     "define i32 @kiln_entry() nounwind {\nentry:\n  %result = call i32 @kiln_fn_0()\n  ret i32 %result\n}\n"))
  (check-equal? (emit-function-module-llvm (reverse fs) ds 32 0) ir)
  (check-equal? (evaluate-function fs 0 '()) 42)
  (check-exn exn:fail:contract? (lambda () (emit-function-module-llvm fs ds 32 1)))
  (check-exn exn:fail:contract? (lambda () (emit-function-module-llvm fs ds 32 9)))
  (check-exn exn:fail:contract?
    (lambda () (emit-function-module-llvm fs
                 (hash-set ds 1 (list (integer-range 0 39) (integer-range 2 2))) 32 0)))
  (define bs (list (function-body 0 '() (invoke 1 (list (literal #f))))
                   (function-body 1 '(0)
                     (branch (reference 0) (literal #f) (literal #t)))))
  (define bi (emit-function-module-llvm bs (hasheqv 0 '() 1 (list (boolean-domain))) 32 0))
  (check-regexp-match #rx"call i1 @kiln_fn_1[(]i1 0[)]" bi)
  (check-regexp-match #rx"phi i1" bi)
  (check-regexp-match #rx"define i1 @kiln_entry" bi)
  (check-equal? (evaluate-function bs 0 '()) #t)
  (define nested (list (function-body 0 '()
                         (branch (literal 0)
                                 (branch (literal #t) (literal 42) (literal 1))
                                 (literal 2)))))
  (check-regexp-match #rx"phi i32 \\[ %v6, %join5 \\]" 
                     (emit-function-module-llvm nested (hasheqv 0 '()) 32 0)))
