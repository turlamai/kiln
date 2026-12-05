#lang racket/base
(module+ test
  (require rackunit racket/file
           "../kiln-frontend/expand.rkt" "../kiln-frontend/module-lower.rkt"
           "../kiln-ir/function-body.rkt" "../kiln-analysis/ranges.rkt"
           "../kiln-backend-llvm/functions.rkt")
  (define dir (make-temporary-file "kiln-module-lower-~a" 'directory))
  (dynamic-wind
   void
   (lambda ()
     (define (fixture name body)
       (define path (build-path dir name))
       (display-to-file (string-append "#lang racket/base\n" body) path #:exists 'truncate/replace)
       path)
     (define (lower path)
       (lower-expanded-module (expansion-result-syntax (expand-trusted-module path))))
     (define source (fixture "valid.rkt"
       "(provide main)\n(define (main) (add 40 2))\n(define (add a b) (+ a b))\n"))
     (define lowered (lower source))
     (define fs (lowered-module-functions lowered))
     (check-equal? (length fs) 2)
     (check-equal? (evaluate-function fs 0 '())
                   (parameterize ([current-namespace (make-base-namespace)])
                     ((dynamic-require source 'main))))
     (check-regexp-match #rx"call i32 @kiln_fn_1" 
       (emit-function-module-llvm fs (hasheqv 0 '() 1 (list (integer-range 40 40) (integer-range 2 2))) 32 0))
     (check-true (immutable? (lowered-module-origins lowered)))
     (check-true (positive? (hash-count (lowered-module-origins lowered))))
     (define shadow (lower (fixture "shadow.rkt"
       "(define (+ a b) (- a b))\n(define (main) (+ 40 2))\n")))
     (check-equal? (evaluate-function (lowered-module-functions shadow) 1 '()) 38)
     (for ([body (in-list
                  '("(define (main) (displayln 1))"
                    "(define (main) (main))"
                    "(define (main x . rest) x)"
                    "(define x 42)\n(define (main) x)"
                    "(define (main) 42)\n(displayln 1)"
                    "(require racket/list)\n(define (main) 42)"
                    "(define (main f) (f 1))"))]
           [i (in-naturals)])
       (check-exn exn:fail? (lambda () (lower (fixture (format "bad~a.rkt" i) body))))))
   (lambda () (delete-directory/files dir))))
