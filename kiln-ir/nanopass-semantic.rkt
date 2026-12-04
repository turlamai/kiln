#lang racket/base
(require nanopass/base racket/match "semantic.rkt"
         "../kiln-analysis/ranges.rkt")
(provide semantic->nanopass nanopass->semantic fold-admitted-constants)
;; Internal interchange grammar: lexical scope and exact integer semantics
;; are still enforced by the semantic verifier, not by grammar shape alone.
(define-language Lsemantic
  (terminals (exact-integer (n)) (boolean (b)))
  (Expr (e)
    (int n)
    (bool b)
    (ref n)
    (bind n e0 e1)
    (choose e0 e1 e2)
    (add e0 e1)
    (sub e0 e1)
    (eq-int e0 e1)))
(define-parser parse-semantic Lsemantic)
(define (semantic->nanopass root)
  (verify-semantic root)
  (define (encode e)
    (match e
      [(literal (? boolean? b)) (list 'bool b)]
      [(literal n) (list 'int n)]
      [(reference id) (list 'ref id)]
      [(bind-one id init body) (list 'bind id (encode init) (encode body))]
      [(branch c t f) (list 'choose (encode c) (encode t) (encode f))]
      [(ir-primitive op (list a b))
       (list (case op
               [(integer-add) 'add]
               [(integer-subtract) 'sub]
               [(integer-equal) 'eq-int])
             (encode a) (encode b))]))
  (parse-semantic (encode root)))
(define (nanopass->semantic ir)
  (define (decode e)
    (match e
      [(list 'int n) (literal n)]
      [(list 'bool b) (literal b)]
      [(list 'ref id) (reference id)]
      [(list 'bind id init body) (bind-one id (decode init) (decode body))]
      [(list 'choose c t f) (branch (decode c) (decode t) (decode f))]
      [(list (and op (or 'add 'sub 'eq-int)) a b)
       (ir-primitive (case op
                       [(add) 'integer-add]
                       [(sub) 'integer-subtract]
                       [(eq-int) 'integer-equal])
                     (list (decode a) (decode b)))]))
  (define root (decode (unparse-Lsemantic ir)))
  (verify-semantic root)
  root)

;; Admission precedes optimization: folding must never conceal overflow,
;; unsupported operand types, or rejected branches in the original program.
;; Keep branches and bindings intact; do not discard source computations.
(define-pass fold-constants : Lsemantic (ir) -> Lsemantic ()
  (Expr : Expr (ir) -> Expr ()
    [(add ,[e0] ,[e1])
     (nanopass-case (Lsemantic Expr) e0
       [(int ,n0)
        (nanopass-case (Lsemantic Expr) e1
          [(int ,n1) `(int ,(+ n0 n1))]
          [else `(add ,e0 ,e1)])]
       [else `(add ,e0 ,e1)])]
    [(sub ,[e0] ,[e1])
     (nanopass-case (Lsemantic Expr) e0
       [(int ,n0)
        (nanopass-case (Lsemantic Expr) e1
          [(int ,n1) `(int ,(- n0 n1))]
          [else `(sub ,e0 ,e1)])]
       [else `(sub ,e0 ,e1)])]
    [(eq-int ,[e0] ,[e1])
     (nanopass-case (Lsemantic Expr) e0
       [(int ,n0)
        (nanopass-case (Lsemantic Expr) e1
          [(int ,n1) `(bool ,(= n0 n1))]
          [else `(eq-int ,e0 ,e1)])]
       [else `(eq-int ,e0 ,e1)])]))
(define (fold-admitted-constants root width)
  (analyze-signed-integers root width)
  (define optimized
    (nanopass->semantic (fold-constants (semantic->nanopass root))))
  (analyze-signed-integers optimized width)
  optimized)
