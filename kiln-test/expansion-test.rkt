#lang racket/base
(require racket/file racket/list
         "../kiln-frontend/expand.rkt")

;; Syntax traversal here is a fixture query, not a production semantic walker.
(define (identifiers stx name)
  (cond
    [(identifier? stx) (if (eq? (syntax-e stx) name) (list stx) '())]
    [(syntax? stx) (identifiers (syntax-e stx) name)]
    [(pair? stx) (append (identifiers (car stx) name)
                         (identifiers (cdr stx) name))]
    [(vector? stx) (append-map (lambda (x) (identifiers x name))
                                (vector->list stx))]
    [else '()]))

(module+ test
  (require rackunit)
  (define directory (make-temporary-file "kiln-expansion-~a" 'directory))
  (dynamic-wind
    void
    (lambda ()
      (define (fixture name body)
        (define p (build-path directory name))
        (display-to-file body p #:exists 'truncate/replace)
        p)
      (define source
        (fixture "bindings.rkt"
                 (string-append
                  "#lang racket/base\n"
                  "(require (rename-in racket/base [+ imported-add])\n"
                  "         (for-syntax racket/base racket/list))\n"
                  "(define-syntax (answer stx)\n"
                  "  (datum->syntax stx (first '(42))))\n"
                  "(define (run imported-add) (imported-add 1 2))\n"
                  "(define result (let ([+ (lambda (a b) a)]) (+ 1 2)))\n"
                  "(define other (imported-add (answer) 1))\n")))
      (define result (expand-trusted-module source))
      (define expanded (expansion-result-syntax result))
      (check-true (syntax? expanded))
      (check-not-false (syntax-source expanded))
      (define bindings
        (map binding-at-phase (identifiers expanded 'imported-add)))
      (check-not-false (member 'lexical bindings))
      (check-true (ormap list? bindings))
      (check-not-false
       (member 'lexical (map binding-at-phase (identifiers expanded '+))))
      (define phases (map car (expansion-result-explicit-imports result)))
      (check-not-false (member 0 phases))
      (check-not-false (member 1 phases))
      (check-exn exn:fail:syntax?
                 (lambda ()
                   (expand-trusted-module
                    (fixture "unbound.rkt"
                             "#lang racket/base\n(definitely-unbound-kiln-name 1)\n"))))
      (check-exn exn:fail?
                 (lambda ()
                   (expand-trusted-module (fixture "empty.rkt" ""))))
      (check-exn exn:fail?
                 (lambda ()
                   (expand-trusted-module
                    (fixture "multiple.rkt"
                             "(module a racket/base 1)\n(module b racket/base 2)\n")))))
    (lambda () (delete-directory/files directory))))
