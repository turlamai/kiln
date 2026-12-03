#lang racket/base
(require racket/file racket/list "../kiln-frontend/expand.rkt")

;; The oracle evaluates the ordinary module independently of the frontend.
;; These fixtures demonstrate direct imports, not transitive target admission.
(define (quoted-value? node expected)
  (cond
    [(syntax? node)
     (define parts (syntax->list node))
     (or (and parts (= (length parts) 2)
              (eq? (syntax-e (car parts)) 'quote)
              (equal? (syntax->datum (cadr parts)) expected))
         (quoted-value? (syntax-e node) expected))]
    [(pair? node)
     (or (quoted-value? (car node) expected)
         (quoted-value? (cdr node) expected))]
    [else #f]))

(module+ test
  (require rackunit)
  (define directory (make-temporary-file "kiln-cross-module-~a" 'directory))
  (dynamic-wind
    void
    (lambda ()
      (define (fixture name body)
        (define path (build-path directory name))
        (display-to-file body path #:exists 'truncate/replace)
        path)
      (fixture "helper.rkt"
               "#lang racket/base\n(provide answer)\n(define answer 73)\n")
      (fixture "macros.rkt"
               (string-append
                "#lang racket/base\n"
                "(require (for-syntax racket/base \"helper.rkt\"))\n"
                "(provide answer-form)\n"
                "(define-syntax (answer-form stx) (datum->syntax stx answer))\n"))
      (define source
        (fixture "main.rkt"
                 (string-append
                  "#lang racket/base\n"
                  "(require \"macros.rkt\")\n"
                  "(provide result)\n"
                  "(define result (answer-form))\n")))
      (define expanded (expand-trusted-module source))
      (check-true (quoted-value? (expansion-result-syntax expanded) 73))
      (check-not-false (assoc 0 (expansion-result-explicit-imports expanded)))
      (define macro-module (expand-trusted-module (build-path directory "macros.rkt")))
      (check-not-false (assoc 1 (expansion-result-explicit-imports macro-module)))
      (parameterize ([current-namespace (make-base-namespace)])
        (check-equal? (dynamic-require source 'result) 73))
      ;; A missing relative module must fail rather than invent a dependency.
      (check-exn exn:fail?
                 (lambda ()
                   (expand-trusted-module
                    (fixture "missing.rkt"
                             "#lang racket/base\n(require \"absent.rkt\")\n")))))
    (lambda () (delete-directory/files directory))))
