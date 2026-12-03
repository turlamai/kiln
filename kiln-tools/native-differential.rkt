#lang racket/base
(require racket/file racket/system
         "../kiln-frontend/lower.rkt"
         "../kiln-ir/semantic.rkt"
         "../kiln-backend-llvm/emit.rkt")
;; Host-only evidence. The C file is an independent test harness, not a
;; transpilation backend. Explicit tool paths are mandatory; no silent skips.
(define args (current-command-line-arguments))
(unless (= (vector-length args) 2)
  (raise-user-error 'native-differential "usage: racket kiln-tools/native-differential.rkt OPT CLANG"))
(define (tool i)
  (or (find-executable-path (vector-ref args i))
      (raise-user-error 'native-differential "missing tool: ~a" (vector-ref args i))))
(define opt (tool 0))
(define clang (tool 1))
(define (run! exe . arguments)
  (unless (apply system* exe arguments)
    (raise-user-error 'native-differential "command failed: ~a ~a" exe arguments)))
(run! opt "--version")
(run! clang "--version")
(define dir (make-temporary-file "kiln-native-~a" 'directory))
(define (write! name contents)
  (define p (build-path dir name))
  (display-to-file contents p #:exists 'truncate/replace)
  p)
(define (test-case stx expected)
  (define root (lowered-expression-root (lower-expanded-expression (expand stx))))
  (define observed (evaluate-semantic root))
  (unless (equal? observed expected)
    (raise-arguments-error 'native-differential
                           "semantic reference disagrees with desktop Racket"
                           "expression" (syntax->datum stx)
                           "expected" expected "observed" observed))
  (define boolean-result? (boolean? expected))
  (define ir (write! "entry.ll" (emit-pure-llvm root 32)))
  (run! opt "-passes=verify" "-disable-output" ir)
  ;; Compare full signed 32-bit results inside a test harness; exit status
  ;; alone would alias negative values and values separated by 256.
  (define harness
    (write! "oracle.c"
            (string-append
             "#include <stdint.h>\n#include <stdbool.h>\n"
             (if boolean-result? "extern bool kiln_entry(void);\n"
                 "extern int32_t kiln_entry(void);\n")
             (format "int main(void) { return kiln_entry() == (~a) ? 0 : 1; }\n"
                     (cond [(eq? expected #t) "true"]
                           [(eq? expected #f) "false"]
                           [else (number->string expected)])))))
  (define executable (build-path dir "oracle"))
  (for ([level (in-list '("-O0" "-O2"))])
    (run! clang level "-Wno-override-module" ir harness "-o" executable)
    (run! executable)))
(dynamic-wind
 void
 (lambda ()
   (test-case #'(+ 20 22) (+ 20 22))
   (test-case #'(- 0 257) (- 0 257))
   (test-case #'(+ 2147483646 1) (+ 2147483646 1))
   (test-case #'(- -2147483647 1) (- -2147483647 1))
   (test-case #'(if 0 (if #f 1 2) 3) (if 0 (if #f 1 2) 3))
   (test-case #'(let ([x 10]) (+ x 300)) (let ([x 10]) (+ x 300)))
   (test-case #'(= 2 3) (= 2 3))
   (test-case #'(= 2 2) (= 2 2))
   (test-case #'(if (= 1 1) #f #t) (if (= 1 1) #f #t))
   ;; Negative control: a valid native program that disagrees with its
   ;; oracle must produce nonzero status, not a successful smoke result.
   (define wrong-ir (write! "wrong.ll"
                            "define i32 @kiln_entry() { entry: ret i32 41 }\n"))
   (define wrong-harness
     (write! "wrong.c"
             "#include <stdint.h>\nextern int32_t kiln_entry(void);\nint main(void) { return kiln_entry() == 42 ? 0 : 1; }\n"))
   (define wrong-executable (build-path dir "wrong-oracle"))
   (run! opt "-passes=verify" "-disable-output" wrong-ir)
   (run! clang "-O2" "-Wno-override-module" wrong-ir wrong-harness "-o" wrong-executable)
   (unless (= (system*/exit-code wrong-executable) 1)
     (raise-user-error 'native-differential "native mismatch control did not return expected failure"))
   (define malformed (write! "malformed.ll"
                             "define i32 @broken() { entry: ret i1 0 }\n"))
   (when (system* opt "-passes=verify" "-disable-output" malformed)
     (raise-user-error 'native-differential "LLVM accepted malformed IR"))
   (displayln "Native differential cases passed (host only)."))
 (lambda () (delete-directory/files dir)))
