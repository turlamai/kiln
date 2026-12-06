#lang racket/base
(require racket/match "ranges.rkt" "function-ranges.rkt"
         "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt")
(provide (struct-out closed-range-proof) infer-closed-ranges)
(struct closed-range-proof (functions proof) #:transparent)
;; Infer from a closed entry. Context exploration is bounded; the independent
;; monomorphic verifier must accept the joined domains before code emission.
(define (infer-closed-ranges functions entry width #:context-limit [limit 4096])
  (verify-functions functions)
  (define (bad msg v) (raise-arguments-error 'infer-closed-ranges msg "value" v))
  (unless (and (exact-integer? width) (<= 2 width 64)) (bad "invalid width" width))
  (unless (exact-positive-integer? limit) (bad "invalid context limit" limit))
  (define table (for/hasheqv ([f (in-list functions)]) (values (function-body-id f) f)))
  (unless (and (exact-nonnegative-integer? entry) (hash-has-key? table entry)
               (null? (function-body-parameters (hash-ref table entry))))
    (bad "expected zero-argument entry" entry))
  (define bound (expt 2 (sub1 width)))
  (define (checked a b)
    (unless (<= (- bound) a b (sub1 bound)) (bad "signed overflow" (list a b)))
    (integer-range a b))
  (define (join a b)
    (match* (a b)
      [((integer-range al ah) (integer-range bl bh)) (checked (min al bl) (max ah bh))]
      [((boolean-domain) (boolean-domain)) (boolean-domain)]
      [(_ _) (bad "mixed representations" (list a b))]))
  (define contexts (make-hash))
  (define domains (make-hasheqv))
  (define count 0)
  (define (call id args)
    (hash-ref! contexts (cons id args)
      (lambda ()
        (set! count (add1 count))
        (when (> count limit) (bad "context budget exhausted" limit))
        (hash-set! domains id
                   (if (hash-has-key? domains id)
                       (map join (hash-ref domains id) args) args))
        (define f (hash-ref table id))
        (walk (function-body-body f)
              (for/hasheqv ([p (in-list (function-body-parameters f))]
                            [a (in-list args)]) (values p a))))))
  (define (walk node env)
    (match node
      [(literal v) (if (boolean? v) (boolean-domain) (checked v v))]
      [(reference id) (hash-ref env id)]
      [(bind-one id init body) (walk body (hash-set env id (walk init env)))]
      [(branch c t f) (walk c env) (join (walk t env) (walk f env))]
      [(invoke id args) (call id (map (lambda (a) (walk a env)) args))]
      [(ir-primitive op (list a b))
       (match* ((walk a env) (walk b env))
         [((integer-range al ah) (integer-range bl bh))
          (case op [(integer-add) (checked (+ al bl) (+ ah bh))]
                   [(integer-subtract) (checked (- al bh) (- ah bl))]
                   [(integer-equal) (boolean-domain)])]
         [(_ _) (bad "integer operands not proved" node)])]))
  (call entry '())
  (define reachable (filter (lambda (f) (hash-has-key? domains (function-body-id f))) functions))
  (define params (for/hasheqv ([(id ds) (in-hash domains)]) (values id ds)))
  (closed-range-proof reachable (analyze-function-ranges reachable params width)))
