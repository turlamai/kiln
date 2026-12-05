#lang racket/base
(require racket/match "semantic.rkt" "../kiln-analysis/call-graph.rkt")
(provide (struct-out function-body) (struct-out invoke)
         verify-functions evaluate-function)
;; Internal closed first-order function feasibility fragment, not a public ABI.
(struct function-body (id parameters body) #:transparent)
(struct invoke (callee arguments) #:transparent)
(define (verify-functions functions)
  (define (bad msg v) (raise-arguments-error 'verify-functions msg "value" v))
  (unless (list? functions) (bad "expected functions" functions))
  (define summaries
    (for/list ([f (in-list functions)])
      (unless (and (function-body? f) (exact-nonnegative-integer? (function-body-id f))
                   (list? (function-body-parameters f)))
        (bad "invalid function" f))
      (define seen (make-hasheqv))
      (define calls '())
      (define (bind! id)
        (unless (and (exact-nonnegative-integer? id) (not (hash-has-key? seen id)))
          (bad "invalid or duplicate local binding" id))
        (hash-set! seen id #t))
      (for ([id (in-list (function-body-parameters f))]) (bind! id))
      (define (visit node scope)
        (match node
          [(literal v) (unless (or (exact-integer? v) (boolean? v)) (bad "invalid literal" node))]
          [(reference id) (unless (memv id scope) (bad "unresolved reference" node))]
          [(bind-one id init body)
           (bind! id) (visit init scope) (visit body (cons id scope))]
          [(branch c t e) (visit c scope) (visit t scope) (visit e scope)]
          [(ir-primitive op args)
           (unless (and (memq op '(integer-add integer-subtract integer-equal))
                        (list? args) (= (length args) 2)) (bad "invalid primitive" node))
           (for ([a (in-list args)]) (visit a scope))]
          [(invoke id args)
           (unless (and (exact-nonnegative-integer? id) (list? args))
             (bad "invalid invocation" node))
           (set! calls (cons (direct-call id (length args)) calls))
           (for ([a (in-list args)]) (visit a scope))]
          [_ (bad "unknown function expression" node)]))
      (visit (function-body-body f) (function-body-parameters f))
      (function-summary (function-body-id f) (length (function-body-parameters f)) (reverse calls))))
  (analyze-call-graph summaries))
;; Independent host semantic oracle, no target interpreter or stack-byte claim.
(define (evaluate-function functions entry arguments)
  (verify-functions functions)
  (define table (for/hasheqv ([f (in-list functions)]) (values (function-body-id f) f)))
  (define (call id args)
    (define f (hash-ref table id (lambda () (error 'evaluate-function "unknown entry: ~a" id))))
    (unless (= (length args) (length (function-body-parameters f)))
      (raise-arguments-error 'evaluate-function "arity mismatch" "function" id "arguments" args))
    (run (function-body-body f)
         (for/hasheqv ([p (in-list (function-body-parameters f))] [v (in-list args)]) (values p v))))
  (define (run node env)
    (match node
      [(literal v) v]
      [(reference id) (hash-ref env id)]
      [(bind-one id init body) (run body (hash-set env id (run init env)))]
      [(branch c t f) (if (run c env) (run t env) (run f env))]
      [(invoke id args) (call id (for/list ([a (in-list args)]) (run a env)))]
      [(ir-primitive op (list a b))
       (define x (run a env))
       (define y (run b env))
       (unless (and (exact-integer? x) (exact-integer? y))
         (raise-arguments-error 'evaluate-function "integer operands required" "left" x "right" y))
       (case op [(integer-add) (+ x y)] [(integer-subtract) (- x y)] [(integer-equal) (= x y)])]))
  (unless (and (exact-nonnegative-integer? entry) (list? arguments)
               (andmap (lambda (v) (or (exact-integer? v) (boolean? v))) arguments))
    (raise-arguments-error 'evaluate-function "invalid entry or arguments" "entry" entry "arguments" arguments))
  (call entry arguments))
