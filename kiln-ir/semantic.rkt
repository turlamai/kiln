#lang racket/base
(require racket/match)
(provide (struct-out literal) (struct-out reference)
         (struct-out bind-one) (struct-out branch) (struct-out ir-primitive)
         verify-semantic evaluate-semantic)
;; Internal pure, single-value fragment. IDs are assigned by a future
;; binding-aware lowering pass, not inferred from identifier spelling.
;; No machine layout or target admission is implied.
(struct literal (value) #:transparent)
(struct reference (id) #:transparent)
(struct bind-one (id initializer body) #:transparent)
(struct branch (condition consequent alternative) #:transparent)
(struct ir-primitive (operation operands) #:transparent)
(define (verify-semantic root)
  (define seen (make-hasheqv))
  (define (bad reason node)
    (raise-arguments-error 'verify-semantic reason "node" node))
  (define (visit node scope)
    (match node
      [(literal v)
       (unless (or (exact-integer? v) (boolean? v))
         (bad "unsupported literal" node))]
      [(reference id)
       (unless (and (exact-nonnegative-integer? id) (memv id scope))
         (bad "unresolved reference" node))]
      [(bind-one id init body)
       (unless (and (exact-nonnegative-integer? id)
                    (not (hash-has-key? seen id)))
         (bad "invalid or duplicate binding ID" node))
       (hash-set! seen id #t)
       (visit init scope)
       (visit body (cons id scope))]
      [(branch condition yes no)
       (visit condition scope) (visit yes scope) (visit no scope)]
      [(ir-primitive op args)
       (unless (and (memq op '(integer-add integer-subtract integer-equal))
                    (list? args) (= (length args) 2))
         (bad "unknown primitive or invalid arity" node))
       (for ([arg (in-list args)]) (visit arg scope))]
      [_ (bad "unknown semantic node" node)]))
  (visit root '())
  (void))
;; Host-only reference oracle. Exact integers deliberately retain Racket
;; semantics; machine overflow/range and fault analysis belong downstream.
(define (evaluate-semantic root)
  (verify-semantic root)
  (define (run node env)
    (match node
      [(literal v) v]
      [(reference id) (hash-ref env id)]
      [(bind-one id init body)
       (run body (hash-set env id (run init env)))]
      [(branch condition yes no)
       (if (run condition env) (run yes env) (run no env))]
      [(ir-primitive op (list left right))
       (define a (run left env))
       (define b (run right env))
       (unless (and (exact-integer? a) (exact-integer? b))
         (raise-arguments-error 'evaluate-semantic "integer operands required"
                                "left" a "right" b))
       (case op
         [(integer-add) (+ a b)]
         [(integer-subtract) (- a b)]
         [(integer-equal) (= a b)])]))
  (run root (hasheqv)))
