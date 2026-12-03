#lang racket/base
(provide (struct-out source-origin)
         syntax-source-origin
         same-binding-at-phase?)

;; Missing coordinates and origin properties remain #f. Macro origins are
;; retained as Racket's raw property, not interpreted as a complete chain.
;; Keep this internal until a normalized, deterministic origin format exists.
(struct source-origin (source line column position span original? macro-origin)
  #:transparent)

(define (syntax-source-origin stx)
  (unless (syntax? stx)
    (raise-argument-error 'syntax-source-origin "syntax?" stx))
  (source-origin (syntax-source stx)
                 (syntax-line stx)
                 (syntax-column stx)
                 (syntax-position stx)
                 (syntax-span stx)
                 (syntax-original? stx)
                 (syntax-property stx 'origin)))

;; Do not confuse equal spelling with binding identity. Unbound identifiers
;; are not evidence of a resolved binding, even if free-identifier=? agrees.
(define (same-binding-at-phase? left right [phase 0])
  (unless (identifier? left)
    (raise-argument-error 'same-binding-at-phase? "identifier?" left))
  (unless (identifier? right)
    (raise-argument-error 'same-binding-at-phase? "identifier?" right))
  (and (identifier-binding left phase)
       (identifier-binding right phase)
       (free-identifier=? left right phase phase)))
