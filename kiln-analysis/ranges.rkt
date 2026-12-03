#lang racket/base
(require racket/match "../kiln-ir/semantic.rkt")
(provide (struct-out integer-range)
         (struct-out boolean-domain)
         (struct-out range-analysis)
         analyze-signed-integers)
;; Conservative analysis of the internal pure fragment only.
;; A successful result proves signed representability for this expression,
;; not target admission, memory usage, ABI, timing or complete Racket coverage.
(struct integer-range (minimum maximum) #:transparent)
(struct boolean-domain () #:transparent)
(struct range-analysis (result facts width) #:transparent)

(define (analyze-signed-integers root width)
  (unless (and (exact-integer? width) (<= 2 width 64))
    (raise-argument-error 'analyze-signed-integers "integer from 2 through 64" width))
  (verify-semantic root)
  (define limit (expt 2 (sub1 width)))
  (define minimum (- limit))
  (define maximum (sub1 limit))
  (define facts (make-hasheq))
  (define (reject node message)
    (raise-arguments-error 'analyze-signed-integers message
                           "node" node "signed width" width))
  (define (checked node lo hi)
    (unless (<= minimum lo hi maximum)
      (reject node "integer range exceeds signed target representation"))
    (integer-range lo hi))
  (define (join node a b)
    (cond
      [(and (integer-range? a) (integer-range? b))
       (checked node (min (integer-range-minimum a) (integer-range-minimum b))
                     (max (integer-range-maximum a) (integer-range-maximum b)))]
      [(and (boolean-domain? a) (boolean-domain? b)) (boolean-domain)]
      [else (reject node "mixed branch value representations are not proved")]))
  (define (visit node env)
    (define fact
      (match node
        [(literal v)
         (if (boolean? v) (boolean-domain) (checked node v v))]
        [(reference id) (hash-ref env id)]
        [(bind-one id init body)
         (define init-fact (visit init env))
         (visit body (hash-set env id init-fact))]
        [(branch condition yes no)
         ;; Check both branches conservatively; no path-sensitive pruning yet.
         (visit condition env)
         (join node (visit yes env) (visit no env))]
        [(ir-primitive op (list left right))
         (define a (visit left env))
         (define b (visit right env))
         (unless (and (integer-range? a) (integer-range? b))
           (reject node "integer primitive operand type is not proved"))
         (define alo (integer-range-minimum a))
         (define ahi (integer-range-maximum a))
         (define blo (integer-range-minimum b))
         (define bhi (integer-range-maximum b))
         (case op
           [(integer-add) (checked node (+ alo blo) (+ ahi bhi))]
           [(integer-subtract) (checked node (- alo bhi) (- ahi blo))]
           [(integer-equal) (boolean-domain)])]))
    (hash-set! facts node fact)
    fact)
  (define result (visit root (hasheqv)))
  (range-analysis result
                  (for/hasheq ([(node fact) (in-hash facts)]) (values node fact))
                  width))
