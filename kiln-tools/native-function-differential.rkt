#lang racket/base
(require racket/file racket/system
         "../kiln-ir/semantic.rkt"
         "../kiln-ir/function-body.rkt"
         "../kiln-analysis/ranges.rkt"
         "../kiln-backend-llvm/functions.rkt")
;; Host-only differential evidence; C is solely an independent test oracle.
(module+ main
  (define args (current-command-line-arguments))
  (unless (= (vector-length args) 2)
    (raise-user-error 'native-function-differential "usage: racket kiln-tools/native-function-differential.rkt OPT CLANG"))
  (define (tool i)
    (or (find-executable-path (vector-ref args i))
        (raise-user-error 'native-function-differential "missing tool: ~a" (vector-ref args i))))
  (define opt (tool 0))
  (define clang (tool 1))
  (define (run! exe . xs)
    (unless (apply system* exe xs)
      (raise-user-error 'native-function-differential "command failed: ~a ~a" exe xs)))
  (define dir (make-temporary-file "kiln-function-native-~a" 'directory))
  (define (write! filename content)
    (define p (build-path dir filename))
    (display-to-file content p #:exists 'truncate/replace)
    p)
  (define (native! ir-text expected [expected-status 0])
    (define ir (write! "functions.ll" ir-text))
    (run! opt "-passes=verify" "-disable-output" ir)
    (define harness
      (write! "oracle.c"
              (string-append
               "#include <stdint.h>\n#include <stdbool.h>\n"
               (if (boolean? expected) "extern bool kiln_entry(void);\n"
                   "extern int32_t kiln_entry(void);\n")
               (format "int main(void) { return kiln_entry() == (~a) ? 0 : 1; }\n"
                       (cond [(eq? expected #t) "true"]
                             [(eq? expected #f) "false"]
                             [else (number->string expected)])))))
    (define exe (build-path dir "oracle"))
    (for ([level (in-list '("-O0" "-O2"))])
      (run! clang level "-Wno-override-module" ir harness "-o" exe)
      (define actual (system*/exit-code exe))
      (unless (= actual expected-status)
        (raise-arguments-error 'native-function-differential "native result mismatch"
                               "optimization" level "status" actual "expected-status" expected-status))))
  (define (case! fs ds expected)
    (define observed (evaluate-function fs 0 '()))
    (unless (equal? observed expected)
      (raise-arguments-error 'native-function-differential "reference oracle mismatch"
                             "expected" expected "observed" observed))
    (native! (emit-function-module-llvm fs ds 32 0) expected))
  (define (op name a b) (ir-primitive name (list a b)))
  (define (r lo hi) (integer-range lo hi))
  (define (binary! name a b expected)
    (case! (list (function-body 0 '() (invoke 1 (list (literal a) (literal b))))
                 (function-body 1 '(0 1) (op name (reference 0) (reference 1))))
           (hasheqv 0 '() 1 (list (r a a) (r b b))) expected))
  (dynamic-wind
   void
   (lambda ()
     (run! opt "--version")
     (run! clang "--version")
     (binary! 'integer-add 40 2 (+ 40 2))
     (binary! 'integer-subtract 0 257 (- 0 257))
     (binary! 'integer-add 2147483646 1 (+ 2147483646 1))
     (binary! 'integer-subtract -2147483647 1 (- -2147483647 1))
     (binary! 'integer-equal 2 3 (= 2 3))
     (binary! 'integer-equal 2 2 (= 2 2))
     (case! (list (function-body 0 '() (invoke 1 (list (literal 40))))
                  (function-body 1 '(0)
                    (bind-one 1 (invoke 2 (list (reference 0))) 
                              (op 'integer-add (reference 1) (literal 2))))
                  (function-body 2 '(0) (reference 0)))
            (hasheqv 0 '() 1 (list (r 0 40)) 2 (list (r 0 40))) 42)
     (case! (list (function-body 0 '()
                    (branch (literal 0)
                            (branch (invoke 1 (list (literal #f)))
                                    (literal 42) (literal 2))
                            (literal 3)))
                  (function-body 1 '(0)
                    (branch (reference 0) (literal #f) (literal #t))))
            (hasheqv 0 '() 1 (list (boolean-domain)))
            (if 0 (if (not #f) 42 2) 3))
     ;; Valid code producing the wrong value must fail at both optimization levels.
     (native! "define internal i32 @f() { entry: ret i32 41 }\ndefine i32 @kiln_entry() { entry: %v = call i32 @f()\n ret i32 %v }\n" 42 1)
     ;; Opaque pointers allow mismatched direct-call signatures through the LLVM
     ;; verifier. Kiln must reject arity mismatch before emission; use an
     ;; explicitly typed malformed call for the LLVM negative control.
     (define rejected? #f)
     (with-handlers ([exn:fail:contract? (lambda (_) (set! rejected? #t))])
       (emit-function-module-llvm
        (list (function-body 0 '() (invoke 1 '()))
              (function-body 1 '(0) (reference 0)))
        (hasheqv 0 '() 1 (list (r 0 1))) 32 0))
     (unless rejected?
       (raise-user-error 'native-function-differential "Kiln accepted wrong call arity"))
     (define bad (write! "bad.ll"
                         "define internal i32 @f(i32 %p) { entry: ret i32 %p }\ndefine i32 @kiln_entry() { entry: %v = call i32 (i32) @f()\n ret i32 %v }\n"))
     (when (system* opt "-passes=verify" "-disable-output" bad)
       (raise-user-error 'native-function-differential "LLVM accepted invalid call"))
     (displayln "Native multi-function differential cases passed (host only)."))
   (lambda () (delete-directory/files dir))))
