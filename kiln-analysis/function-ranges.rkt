#lang racket/base
(require racket/match
         "ranges.rkt"
         "../kiln-ir/semantic.rkt"
         "../kiln-ir/function-body.rkt")
(provide (struct-out function-range-proof) analyze-function-ranges)
;; Parameter domains are assumptions, not proofs about external callers.
;; Every internal call must prove its actual domains are contained in them.
(struct function-range-proof (width parameters results) #:transparent)
(define (analyze-function-ranges functions parameter-domains width)
  (verify-functions functions)
  (unless (and (exact-integer? width) (<= 2 width 64))
    (raise-argument-error 'analyze-function-ranges "integer from 2 through 64" width))
  (define limit (expt 2 (sub1 width)))
  (define (bad msg v)
    (raise-arguments-error 'analyze-function-ranges msg "value" v "width" width))
  (define (checked lo hi)
    (unless (and (exact-integer? lo) (exact-integer? hi)
                 (<= (- limit) lo hi (sub1 limit)))
      (bad "range outside signed representation" (list lo hi)))
    (integer-range lo hi))
  (define (domain d)
    (match d
      [(integer-range lo hi) (checked lo hi)]
      [(boolean-domain) d]
      [_ (bad "invalid parameter domain" d)]))
  (define table
    (for/hasheqv ([f (in-list functions)]) (values (function-body-id f) f)))
  (unless (and (hash? parameter-domains)
               (= (hash-count parameter-domains) (hash-count table)))
    (bad "expected one parameter-domain list per function" parameter-domains))
  (define params
    (for/hasheqv ([(id f) (in-hash table)])
      (define ds (hash-ref parameter-domains id #f))
      (unless (and (list? ds) (= (length ds) (length (function-body-parameters f))))
        (bad "missing or invalid parameter domains" id))
      (values id (map domain ds))))
  (define (contained? actual expected)
    (match* (actual expected)
      [((integer-range a b) (integer-range c d)) (<= c a b d)]
      [((boolean-domain) (boolean-domain)) #t]
      [(_ _) #f]))
  (define (join a b)
    (match* (a b)
      [((integer-range al ah) (integer-range bl bh))
       (checked (min al bl) (max ah bh))]
      [((boolean-domain) (boolean-domain)) (boolean-domain)]
      [(_ _) (bad "mixed branch representations" (list a b))]))
  (define results (make-hasheqv))
  (define (infer id)
    (hash-ref! results id
      (lambda ()
        (define f (hash-ref table id))
        (walk (function-body-body f)
              (for/hasheqv ([p (in-list (function-body-parameters f))]
                            [d (in-list (hash-ref params id))])
                (values p d))))))
  (define (walk node env)
    (match node
      [(literal v) (if (boolean? v) (boolean-domain) (checked v v))]
      [(reference id) (hash-ref env id)]
      [(bind-one id init body) (walk body (hash-set env id (walk init env)))]
      [(branch c t f) (walk c env) (join (walk t env) (walk f env))]
      [(invoke id args)
       (for ([arg (in-list args)] [expected (in-list (hash-ref params id))])
         (define actual (walk arg env))
         (unless (contained? actual expected)
           (bad "call argument domain not contained in parameter domain"
                (list id actual expected))))
       (infer id)]
      [(ir-primitive op (list a b))
       (match* ((walk a env) (walk b env))
         [((integer-range al ah) (integer-range bl bh))
          (case op
            [(integer-add) (checked (+ al bl) (+ ah bh))]
            [(integer-subtract) (checked (- al bh) (- ah bl))]
            [(integer-equal) (boolean-domain)])]
         [(_ _) (bad "integer operands not proved" node)])]))
  ;; verify-functions already proved the closed graph acyclic.
  (for ([id (in-list (sort (hash-keys table) <))]) (infer id))
  (function-range-proof width params
    (for/hasheqv ([(id d) (in-hash results)]) (values id d))))
