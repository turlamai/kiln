#lang racket/base
(module+ test
  (require rackunit "../kiln-analysis/thumb-calls.rkt" "../kiln-analysis/native-stack.rkt"
           "../kiln-analysis/native-frames.rkt")
  (define (i addr size op . args) (thumb-instruction addr size op args))
  (define (f name start size . ins) (thumb-function name start size ins))
  (define leaf (f "leaf" 16 4 (i 16 2 'movs "r0" 42) (i 18 2 'bx "lr")))
  (define entry (f "entry" 0 6 (i 0 4 'bl 16) (i 4 2 'bx "lr")))
  (define rows (extract-restricted-thumb-calls (list leaf entry)))
  (check-equal? rows (list (native-function-calls "entry" (list (native-call "leaf" 'direct)))
                           (native-function-calls "leaf" '())))
  (check-equal? (analyze-native-stack (list (native-frame "entry" 8 "static")
                                          (native-frame "leaf" 4 "static"))
                                     '("entry" "leaf") rows "entry" 12)
                (conditional-native-stack 12 '("entry" "leaf") 12 #t))
  (check-equal? (extract-restricted-thumb-calls
                 (list (f "loop" 0 4 (i 0 2 'cmp "r0" 0) (i 2 2 'b 0))))
                (list (native-function-calls "loop" '())))
  (for ([bad (in-list
              (list (f "entry" 0 6 (i 0 4 'bl 18) (i 4 2 'bx "lr"))
                    (f "entry" 0 2 (i 0 2 'bx "r0"))
                    (f "entry" 0 2 (i 0 2 'b 16))
                    (f "entry" 0 2 (i 0 2 'mov "r15" "r0"))
                    (f "entry" 0 2 (i 0 2 'mov "r0" 1))
                    (f "entry" 0 4 (i 0 2 'bx "lr"))
                    (f "entry" 0 4 (i 2 2 'bx "lr"))
                    (f "entry" 0 2 (i 0 2 'pop "pc"))
                    (f "entry" 0 2 (i 0 2 'svc 0))
                    (f "entry" 0 2 (i 0 2 'b 1))))])
    (check-exn exn:fail:contract?
               (lambda () (extract-restricted-thumb-calls (list bad leaf)))))
  (check-exn exn:fail:contract?
             (lambda () (extract-restricted-thumb-calls (list entry entry)))))
