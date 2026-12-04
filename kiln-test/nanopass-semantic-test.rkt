#lang racket/base
(module+ test
  (require rackunit "../kiln-ir/semantic.rkt" "../kiln-ir/nanopass-semantic.rkt")
  (define (op name a b) (ir-primitive name (list a b)))
  (define corpus
    (list (literal 42) (literal #f) (literal (expt 2 80))
          (bind-one 0 (literal 40) (op 'integer-add (reference 0) (literal 2)))
          (branch (literal 0) (literal 42) (literal 0))
          (branch (op 'integer-equal (literal 1) (literal 2))
                  (literal 0) (op 'integer-subtract (literal 50) (literal 8)))
          (bind-one 0 (literal 41)
                    (bind-one 1 (op 'integer-add (reference 0) (literal 1))
                              (reference 1)))))
  (for ([root (in-list corpus)])
    (define restored (nanopass->semantic (semantic->nanopass root)))
    (check-equal? restored root)
    (check-equal? (evaluate-semantic restored) (evaluate-semantic root)))
  (check-exn exn:fail? (lambda () (semantic->nanopass (reference 0))))
  (check-exn exn:fail? (lambda () (semantic->nanopass (literal 1.5))))
  (check-exn exn:fail? (lambda () (semantic->nanopass
                                    (bind-one 0 (reference 0) (literal 1)))))
  (check-exn exn:fail? (lambda () (semantic->nanopass
                                    (ir-primitive 'integer-add (list (literal 1)))))))
