#lang racket/base
(require racket/match racket/string
         "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt"
         "../kiln-analysis/ranges.rkt" "../kiln-analysis/function-ranges.rkt")
(provide emit-function-module-llvm)
;; Closed pure feasibility module. Verified acyclic calls and range-safe integer/boolean\n;; operations have no exception/unwind effects. Revisit nounwind before admitting FFI,\n;; allocation, faults or other effectful operations. All user functions have internal linkage.
;; Only a zero-argument wrapper is externally visible. No target ABI claim.
(define (emit-function-module-llvm functions domains width entry)
  (define proof (analyze-function-ranges functions domains width))
  (define params (function-range-proof-parameters proof))
  (define results (function-range-proof-results proof))
  (unless (and (exact-nonnegative-integer? entry)
               (hash-has-key? params entry) (null? (hash-ref params entry)))
    (raise-arguments-error 'emit-function-module-llvm
                           "expected a known zero-argument entry" "entry" entry))
  (define int-type (format "i~a" width))
  (define (domain-type d) (if (boolean-domain? d) "i1" int-type))
  (define (return-type id) (domain-type (hash-ref results id)))
  (define (name id) (format "@kiln_fn_~a" id))
  (define (emit f)
    (define id (function-body-id f))
    (define lines '())
    (define serial 0)
    (define block "entry")
    (define (line! s) (set! lines (cons s lines)))
    (define (fresh prefix)
      (begin0 (format "~a~a" prefix serial) (set! serial (add1 serial))))
    (define (instruction! s)
      (define reg (string-append "%" (fresh "v")))
      (line! (format "  ~a = ~a" reg s)) reg)
    (define (label! s) (set! block s) (line! (string-append s ":")))
    (define (jump! s) (line! (format "  br label %~a" s)))
    ;; Each result carries its machine type and SSA operand.
    (define (walk node env)
      (match node
        [(literal v)
         (if (boolean? v) (cons "i1" (if v "1" "0"))
             (cons int-type (number->string v)))]
        [(reference n) (hash-ref env n)]
        [(bind-one n init body)
         (walk body (hash-set env n (walk init env)))]
        [(ir-primitive op (list a b))
         (define x (walk a env))
         (define y (walk b env))
         (define opcode (case op [(integer-add) "add"] [(integer-subtract) "sub"]
                               [(integer-equal) "icmp eq"]))
         (cons (if (eq? op 'integer-equal) "i1" int-type)
               (instruction! (format "~a ~a ~a, ~a" opcode int-type (cdr x) (cdr y))))]
        [(invoke target args)
         (define values* (for/list ([arg (in-list args)]) (walk arg env)))
         (define ty (return-type target))
         (cons ty (instruction!
                   (format "call ~a ~a(~a)" ty (name target)
                           (string-join (for/list ([v (in-list values*)])
                                          (format "~a ~a" (car v) (cdr v))) ", "))))]
        [(branch c t e)
         (define test (walk c env))
         (define flag (if (equal? (car test) "i1") (cdr test) "1"))
         (define yes (fresh "then"))
         (define no (fresh "else"))
         (define join (fresh "join"))
         (line! (format "  br i1 ~a, label %~a, label %~a" flag yes no))
         (label! yes)
         (define a (walk t env))
         (define a-block block)
         (jump! join)
         (label! no)
         (define b (walk e env))
         (define b-block block)
         (jump! join)
         (label! join)
         (unless (equal? (car a) (car b)) (error 'emit "branch type invariant"))
         (cons (car a)
               (instruction! (format "phi ~a [ ~a, %~a ], [ ~a, %~a ]"
                                     (car a) (cdr a) a-block (cdr b) b-block)))]))
    (define arguments
      (for/list ([d (in-list (hash-ref params id))] [i (in-naturals)])
        (cons (domain-type d) (format "%p~a" i))))
    (line! (format "define internal ~a ~a(~a) nounwind {" (return-type id) (name id)
                   (string-join (for/list ([v (in-list arguments)])
                                  (format "~a ~a" (car v) (cdr v))) ", ")))
    (label! "entry")
    (define result
      (walk (function-body-body f)
            (for/hasheqv ([p (in-list (function-body-parameters f))]
                          [v (in-list arguments)]) (values p v))))
    (unless (equal? (car result) (return-type id)) (error 'emit "return type invariant"))
    (line! (format "  ret ~a ~a" (car result) (cdr result)))
    (line! "}")
    (string-join (reverse lines) "\n"))
  (define ty (return-type entry))
  (string-append
   (string-join (map emit (sort functions < #:key function-body-id)) "\n\n")
   "\n\n"
   (format "define ~a @kiln_entry() nounwind {\nentry:\n  %result = call ~a ~a()\n  ret ~a %result\n}\n"
           ty ty (name entry) ty)))
