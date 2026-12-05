#lang racket/base
(require "provenance.rkt" "../kiln-ir/semantic.rkt" "../kiln-ir/function-body.rkt")
(provide (struct-out lowered-module) lower-expanded-module)
;; Narrow trusted-source feasibility boundary. No evaluation of module
;; initializers, imports, submodules or arbitrary external calls here.
(struct lowered-module (functions names origins) #:transparent)
(define (lower-expanded-module input)
  (define (fail stx message) (raise-syntax-error 'lower-expanded-module message stx))
  (define (same? a b) (and (identifier? a) (same-binding-at-phase? a b)))
  (define (lookup id env)
    (for/or ([e (in-list env)]) (and (same? id (car e)) (cdr e))))
  (define (op id)
    (cond [(same? id #'+) 'integer-add]
          [(same? id #'-) 'integer-subtract]
          [(same? id #'=) 'integer-equal]
          [else #f]))
  (define origins (make-hasheq))
  (unless (syntax? input) (raise-argument-error 'lower-expanded-module "syntax?" input))
  (define forms
    (syntax-case input ()
      [(m name lang (mb form ...))
       (and (same? #'m #'module) (same? #'mb #'#%plain-module-begin))
       (syntax->list #'(form ...))]
      [_ (fail input "expected expanded module")]))
  ;; Only the expander-generated configure-runtime submodule is ignored:
  ;; it is not instantiated by the closed target. Reject all other
  ;; submodules and initialization forms rather than silently dropping them.
  ;; Exports are not target ABI declarations.
  (define definitions
    (for/list ([form (in-list forms)]
               #:unless
               (syntax-case form ()
                 [(head name lang body ...)
                  (and (same? #'head #'module)
                       (eq? (syntax-e #'name) 'configure-runtime)) #t]
                 [(head . _) (same? #'head #'#%provide) #t]
                 [_ #f]))
      (syntax-case form ()
        [(head (id) (lam (param ...) body))
         (and (same? #'head #'define-values)
              (identifier? #'id) (identifier-binding #'id)
              (same? #'lam #'#%plain-lambda)
              (andmap (lambda (p) (and (identifier? p)
                                     (eq? (identifier-binding p) 'lexical)))
                      (syntax->list #'(param ...))))
         (list #'id (syntax->list #'(param ...)) #'body)]
        [_ (fail form "unsupported module form; expected fixed-arity function definition")])))
  (when (null? definitions) (fail input "no function definitions"))
  (define names
    (for/list ([d (in-list definitions)] [id (in-naturals)])
      (cons (car d) id)))
  (define functions
    (for/list ([d (in-list definitions)] [id (in-naturals)])
      (define parameters (cadr d))
      (define next (length parameters))
      (define env (for/list ([p (in-list parameters)] [i (in-naturals)]) (cons p i)))
      (define (walk stx env)
        (define node
          (cond
            [(identifier? stx)
             (define local (lookup stx env))
             (unless local (fail stx "unresolved local reference or first-class function"))
             (reference local)]
            [else
             (syntax-case stx ()
               [(head datum)
                (same? #'head #'quote)
                (let ([v (syntax->datum #'datum)])
                  (unless (or (exact-integer? v) (boolean? v)) (fail stx "unsupported literal"))
                  (literal v))]
               [(head c t f)
                (same? #'head #'if)
                (branch (walk #'c env) (walk #'t env) (walk #'f env))]
               [(head ([(binder) initializer]) body)
                (and (same? #'head #'let-values) (identifier? #'binder)
                     (eq? (identifier-binding #'binder) 'lexical))
                (let ([n next])
                  (set! next (add1 next))
                  (bind-one n (walk #'initializer env)
                            (walk #'body (cons (cons #'binder n) env))))]
               [(head callee arg ...)
                (and (same? #'head #'#%plain-app) (identifier? #'callee))
                (let* ([target (lookup #'callee names)]
                       [operation (op #'callee)]
                       [args (map (lambda (a) (walk a env)) (syntax->list #'(arg ...)))])
                  (cond [target (invoke target args)]
                        [(and operation (= (length args) 2)) (ir-primitive operation args)]
                        [else (fail #'callee "unsupported call binding or arity")]))]
               [_ (fail stx "unsupported expanded function expression")])]))
        (hash-set! origins node (syntax-source-origin stx))
        node)
      (define f (function-body id (map cdr env) (walk (caddr d) env)))
      (hash-set! origins f (syntax-source-origin (car d)))
      f))
  (verify-functions functions)
  (lowered-module functions names
                  (for/hasheq ([(k v) (in-hash origins)]) (values k v))))
