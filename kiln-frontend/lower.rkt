#lang racket/base
(require "provenance.rkt" "../kiln-ir/semantic.rkt")
(provide (struct-out lowered-expression) lower-expanded-expression)

;; Internal expression-level boundary, not module admission. The input must
;; already be fully expanded at phase zero using official Racket expansion.
;; No evaluation, arbitrary calls, module initialization or target emission.
(struct lowered-expression (root origins) #:transparent)

(define (lower-expanded-expression input)
  (define next-id 0)
  (define origins (make-hasheq))
  (define (fail stx message)
    (raise-syntax-error 'lower-expanded-expression message stx))
  (define (fresh-id)
    (begin0 next-id (set! next-id (add1 next-id))))
  (define (kernel? actual expected)
    (and (identifier? actual) (same-binding-at-phase? actual expected)))
  (define (lookup stx env)
    (for/or ([entry (in-list env)])
      (and (kernel? stx (car entry)) (cdr entry))))
  (define (operation stx)
    (cond [(kernel? stx #'+) 'integer-add]
          [(kernel? stx #'-) 'integer-subtract]
          [(kernel? stx #'=) 'integer-equal]
          [else #f]))
  (define (walk stx env)
    (define node
      (cond
        [(identifier? stx)
         (define id (lookup stx env))
         (unless id (fail stx "unsupported or unresolved reference"))
         (reference id)]
        [else
         (syntax-case stx ()
           [(head datum)
            (kernel? #'head #'quote)
            (let ([value (syntax->datum #'datum)])
              (unless (or (exact-integer? value) (boolean? value))
                (fail stx "unsupported literal"))
              (literal value))]
           [(head condition yes no)
            (kernel? #'head #'if)
            (branch (walk #'condition env)
                    (walk #'yes env)
                    (walk #'no env))]
           [(head ([(binder) initializer]) body)
            (and (kernel? #'head #'let-values)
                 (identifier? #'binder)
                 (eq? (identifier-binding #'binder) 'lexical))
            (let* ([id (fresh-id)]
                   [init (walk #'initializer env)])
              (bind-one id init (walk #'body (cons (cons #'binder id) env))))]
           [(head callee left right)
            (kernel? #'head #'#%plain-app)
            (let ([op (operation #'callee)])
              (unless op (fail #'callee "unsupported application binding"))
              (ir-primitive op (list (walk #'left env) (walk #'right env))))]
           [_ (fail stx "unsupported expanded expression")])]))
    (hash-set! origins node (syntax-source-origin stx))
    node)
  (unless (syntax? input)
    (raise-argument-error 'lower-expanded-expression "syntax?" input))
  (define root (walk input '()))
  (verify-semantic root)
  (lowered-expression root
                      (for/hasheq ([(node origin) (in-hash origins)])
                        (values node origin))))
