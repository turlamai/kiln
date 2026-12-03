#lang racket/base
(require "../kiln-frontend/provenance.rkt"
         (rename-in racket/base [+ imported-add]))

(module+ test
  (require rackunit)
  (define in (open-input-string "  item\n"))
  (port-count-lines! in)
  (define stx (read-syntax 'fixture in))
  (define origin (syntax-source-origin stx))
  (check-equal? (source-origin-source origin) 'fixture)
  (check-equal? (source-origin-line origin) 1)
  (check-equal? (source-origin-column origin) 2)
  (check-equal? (source-origin-position origin) 3)
  (check-equal? (source-origin-span origin) 4)
  (define synthetic (syntax-source-origin (datum->syntax #f 'generated)))
  (check-false (source-origin-source synthetic))
  (check-false (source-origin-line synthetic))
  (check-false (source-origin-span synthetic))
  (define marked (syntax-property stx 'origin (list stx)))
  (check-equal? (source-origin-macro-origin (syntax-source-origin marked))
                (list stx))
  (check-true (same-binding-at-phase? #'+ #'imported-add))
  (check-false (same-binding-at-phase? #'+ #'-))
  ;; Quoting syntax inside a runtime let does not establish an expanded
  ;; lexical binding. Inspect the actual binder and use after expansion.
  (syntax-case (expand #'(let ([+ 1]) +)) ()
    [(_ ([(binder) rhs]) use)
     (begin
       (check-equal? (identifier-binding #'use) 'lexical)
       (check-true (same-binding-at-phase? #'binder #'use))
       (check-false (same-binding-at-phase? #'use #'imported-add)))])
  (define unknown (datum->syntax #f 'unknown-kiln-binding))
  (check-false (same-binding-at-phase? unknown unknown))
  (check-exn exn:fail:contract? (lambda () (syntax-source-origin 'not-syntax)))
  (check-exn exn:fail:contract?
             (lambda () (same-binding-at-phase? #'(+ 1 2) #'+))))
