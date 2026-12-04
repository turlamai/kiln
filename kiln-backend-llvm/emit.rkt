#lang racket/base
(require racket/match racket/string
         "../kiln-ir/semantic.rkt" "../kiln-analysis/ranges.rkt")
(provide emit-pure-llvm)
;; Internal host experiment: one closed, pure expression as a function.
;; No ABI, target triple, layout or firmware admission is claimed.
;; Recompute range facts for this exact tree instead of trusting stale facts.
(define (emit-pure-llvm root width)
  (define analysis (analyze-signed-integers root width))
  (define facts (range-analysis-facts analysis))
  (define integer-type (format "i~a" width))
  (define (type-of node)
    (if (boolean-domain? (hash-ref facts node)) "i1" integer-type))
  (define lines '())
  (define serial 0)
  (define current-block "entry")
  (define (line! text) (set! lines (cons text lines)))
  (define (fresh prefix)
    (begin0 (format "~a~a" prefix serial) (set! serial (add1 serial))))
  (define (label! name) (set! current-block name) (line! (string-append name ":")))
  (define (instruction! text)
    (define id (string-append "%" (fresh "v")))
    (line! (format "  ~a = ~a" id text))
    id)
  (define (jump! target) (line! (format "  br label %~a" target)))
  (define (walk node env)
    (match node
      [(literal v)
       (cond [(eq? v #t) "1"] [(eq? v #f) "0"] [else (number->string v)])]
      [(reference id) (hash-ref env id)]
      [(bind-one id init body)
       (define value (walk init env))
       (walk body (hash-set env id value))]
      [(ir-primitive op (list left right))
       (define a (walk left env))
       (define b (walk right env))
       (define opcode
         (case op [(integer-add) "add"] [(integer-subtract) "sub"]
                  [(integer-equal) "icmp eq"]))
       (instruction! (format "~a ~a ~a, ~a" opcode integer-type a b))]
      [(branch condition yes no)
       (define tested (walk condition env))
       ;; Only #f is false in Racket; every integer, including zero, is true.
       (define flag (if (equal? (type-of condition) "i1") tested "1"))
       (define yes-label (fresh "then"))
       (define no-label (fresh "else"))
       (define join-label (fresh "join"))
       (line! (format "  br i1 ~a, label %~a, label %~a" flag yes-label no-label))
       (label! yes-label)
       (define a (walk yes env))
       (define a-block current-block)
       (jump! join-label)
       (label! no-label)
       (define b (walk no env))
       (define b-block current-block)
       (jump! join-label)
       (label! join-label)
       (instruction! (format "phi ~a [ ~a, %~a ], [ ~a, %~a ]"
                             (type-of node) a a-block b b-block))]))
  (line! (format "define ~a @kiln_entry() {" (type-of root)))
  (label! "entry")
  (define result (walk root (hasheqv)))
  (line! (format "  ret ~a ~a" (type-of root) result))
  (line! "}")
  (string-append (string-join (reverse lines) "\n") "\n"))
