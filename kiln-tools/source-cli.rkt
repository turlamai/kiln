#lang racket/base
(require racket/cmdline racket/file "source-driver.rkt")
(provide run-source-cli)
;; Internal experimental CLI; no target selection or installed command yet.
(define (run-source-cli argv)
  (define entry 'main)
  (define width 32)
  (define output #f)
  (command-line
   #:program "kiln-source"
   #:argv argv
   #:once-each
   [("--entry") name "Zero-argument entry name" (set! entry (string->symbol name))]
   [("--width") bits "Signed integer width (2–64)" (set! width (string->number bits))]
   [("-o" "--output") path "New LLVM IR output file" (set! output path)]
   #:args (source)
   (define result (compile-trusted-source source #:entry entry #:width width))
   (if output
       (display-to-file (source-compilation-llvm result) output #:exists 'error)
       (display (source-compilation-llvm result)))))
(module+ main (run-source-cli (current-command-line-arguments)))
