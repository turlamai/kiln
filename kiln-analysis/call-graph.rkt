#lang racket/base
(require racket/list)
(provide (struct-out direct-call)
         (struct-out function-summary)
         (struct-out call-graph)
         analyze-call-graph)
;; Internal feasibility contract. IDs come from binding resolution, not names.
;; Depth counts active functions, NOT target stack bytes.
(struct direct-call (callee arity) #:transparent)
(struct function-summary (id arity calls) #:transparent)
(struct call-graph (edges depths) #:transparent)
(define (analyze-call-graph functions)
  (define (reject reason value)
    (raise-arguments-error 'analyze-call-graph reason "value" value))
  (unless (list? functions) (reject "expected function summaries" functions))
  (define signatures (make-hasheqv))
  (for ([f (in-list functions)])
    (unless (and (function-summary? f)
                 (exact-nonnegative-integer? (function-summary-id f))
                 (exact-nonnegative-integer? (function-summary-arity f))
                 (list? (function-summary-calls f)))
      (reject "invalid function summary" f))
    (define id (function-summary-id f))
    (when (hash-has-key? signatures id) (reject "duplicate function ID" id))
    (hash-set! signatures id (function-summary-arity f)))
  (define edges
    (for/hasheqv ([f (in-list functions)])
      (define targets
        (for/list ([c (in-list (function-summary-calls f))])
          (unless (and (direct-call? c)
                       (exact-nonnegative-integer? (direct-call-callee c))
                       (exact-nonnegative-integer? (direct-call-arity c)))
            (reject "invalid direct call" c))
          (define target (direct-call-callee c))
          (unless (hash-has-key? signatures target)
            (reject "unresolved direct call" c))
          (unless (= (hash-ref signatures target) (direct-call-arity c))
            (reject "direct call arity mismatch" c))
          target))
      (values (function-summary-id f) (sort (remove-duplicates targets) <))))
  (define active (make-hasheqv))
  (define depths (make-hasheqv))
  (define (visit id)
    (cond
      [(hash-has-key? active id) (reject "recursive direct call graph" id)]
      [(hash-has-key? depths id) (hash-ref depths id)]
      [else
       (hash-set! active id #t)
       (define depth
         (add1 (for/fold ([maximum 0]) ([target (in-list (hash-ref edges id))])
                 (max maximum (visit target)))))
       (hash-remove! active id)
       (hash-set! depths id depth)
       depth]))
  ;; Include disconnected functions: a closed module is the proof boundary.
  (for ([id (in-list (sort (hash-keys edges) <))]) (visit id))
  (call-graph edges
              (for/hasheqv ([(id depth) (in-hash depths)])
                (values id depth))))
