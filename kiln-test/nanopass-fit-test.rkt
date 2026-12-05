#lang racket/base
(module+ test
  (require rackunit nanopass/base)
  ;; Independent fit experiment: this is not the public source grammar.
  ;; A pass changes the representation while retaining expression meaning.
  (define-language Lsource
    (terminals (integer (n)))
    (Expr (e)
      n
      (plus e0 e1)))
  (define-language Llowered
    (terminals (integer (n)))
    (Expr (e)
      n
      (add e0 e1)))
  (define-parser parse-source Lsource)
  (define-parser parse-lowered Llowered)
  (define-pass lower : Lsource (ir) -> Llowered ()
    (Expr : Expr (ir) -> Expr ()
      [(plus ,[e0] ,[e1]) `(add ,e0 ,e1)]))
  (define input '(plus (plus 1 2) 39))
  (define parsed (parse-source input))
  (check-equal? (unparse-Lsource parsed) input)
  (check-equal? (unparse-Llowered (lower parsed)) '(add (add 1 2) 39))
  (check-equal? (unparse-Llowered (lower (parse-source -7))) -7)
  (check-exn exn:fail? (lambda () (parse-source '(plus 1))))
  (check-exn exn:fail? (lambda () (parse-source '(unknown 1 2))))
  (check-exn exn:fail? (lambda () (parse-lowered '(plus 1 2)))))
