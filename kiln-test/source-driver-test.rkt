#lang racket/base
(module+ test
  (require rackunit racket/file "../kiln-analysis/closed-ranges.rkt"
           "../kiln-analysis/ranges.rkt" "../kiln-analysis/function-ranges.rkt"
           "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt"
           "../kiln-tools/source-driver.rkt")
  (define fs
    (list (function-body 0 '() (branch (literal #t)
                                       (invoke 1 (list (literal 40)))
                                       (invoke 1 (list (literal 10)))))
          (function-body 1 '(0) (ir-primitive 'integer-add (list (reference 0) (literal 2))))
          (function-body 2 '(0) (reference 0))))
  (define closed (infer-closed-ranges fs 0 8))
  (define p (closed-range-proof-proof closed))
  (check-equal? (map function-body-id (closed-range-proof-functions closed)) '(0 1))
  (check-equal? (function-range-proof-parameters p) (hasheqv 0 '() 1 (list (integer-range 10 40))))
  (check-equal? (hash-ref (function-range-proof-results p) 0) (integer-range 12 42))
  (check-exn exn:fail:contract? (lambda () (infer-closed-ranges fs 1 8)))
  (check-exn exn:fail:contract? (lambda () (infer-closed-ranges fs 0 8 #:context-limit 1)))
  (check-exn exn:fail:contract? (lambda () (infer-closed-ranges fs 0 6)))
  ;; Individually safe calls can be unsafe after loss of correlation.
  (define correlated
    (list (function-body 0 '() (branch (literal #t)
                                       (invoke 1 (list (literal 127) (literal 0)))
                                       (invoke 1 (list (literal 0) (literal 127)))))
          (function-body 1 '(0 1) (ir-primitive 'integer-add (list (reference 0) (reference 1))))))
  (check-exn exn:fail:contract? (lambda () (infer-closed-ranges correlated 0 8)))
  (define dir (make-temporary-file "kiln-driver-~a" 'directory))
  (dynamic-wind void
    (lambda ()
      (define path (build-path dir "main.rkt"))
      (display-to-file "#lang racket/base\n(provide main)\n(define (main) (add 40 2))\n(define (add a b) (+ a b))\n" path)
      (define compiled (compile-trusted-source path))
      (check-regexp-match #rx"call i32 @kiln_fn_1" (source-compilation-llvm compiled))
      (check-equal? (hash-ref (function-range-proof-results (source-compilation-proof compiled))
                              (source-compilation-entry compiled)) (integer-range 42 42))
      (check-exn exn:fail:contract? (lambda () (compile-trusted-source path #:entry 'missing))))
    (lambda () (delete-directory/files dir))))
