#lang racket/base
(require racket/file racket/system racket/port racket/string
         "source-driver.rkt" "../kiln-analysis/native-frames.rkt")
;; Cross-object/link feasibility only. Synthetic memory regions are not a BSP.
;; No vector table, reset handler, runtime, flashing or device execution.
(module+ main
  (define args (current-command-line-arguments))
  (unless (= (vector-length args) 4)
    (raise-user-error 'cortex-m4-object
                      "usage: racket kiln-tools/cortex-m4-object.rkt OPT CLANG LLD READOBJ"))
  (define (tool i)
    (or (find-executable-path (vector-ref args i))
        (raise-user-error 'cortex-m4-object "missing tool: ~a" (vector-ref args i))))
  (define opt (tool 0))
  (define clang (tool 1))
  (define lld (tool 2))
  (define readobj (tool 3))
  (define (run! exe . xs)
    (unless (apply system* exe xs)
      (raise-user-error 'cortex-m4-object "command failed: ~a ~a" exe xs)))
  (define (capture! exe . xs)
    (define out (open-output-string))
    (parameterize ([current-output-port out]) (apply run! exe xs))
    (get-output-string out))
  (define (need rx value)
    (unless (regexp-match? rx value)
      (raise-arguments-error 'cortex-m4-object "missing expected output evidence"
                             "pattern" rx "output" value)))
  (define dir (make-temporary-file "kiln-arm-object-~a" 'directory))
  (define (write! filename content)
    (define p (build-path dir filename))
    (display-to-file content p #:exists 'error)
    p)
  (define target-flags
    '("--target=arm-none-eabi" "-mcpu=cortex-m4" "-mthumb" "-mfloat-abi=soft"))
  (define (arm-headers! path)
    (define s (capture! readobj "--file-headers" "--arch-specific" path))
    (need #rx"Format: elf32-littlearm" s)
    (need #rx"Machine: EM_ARM" s)
    ;; ARM EABI attributes describe the actual object, not just CLI flags.
    (need #rx"ARM v7E-M" s)
    (displayln s))
  (define (link-check! path)
    (define s (capture! readobj "--file-headers" "--sections" "--symbols" "--relocations" path))
    (need #rx"Type: Executable" s)
    (need #rx"Entry: 0x[0-9A-Fa-f]*[13579bBdDfF]" s)
    (need #rx"Name: kiln_entry" s)
    (need #rx"Name: .text" s)
    (need #rx"Address: 0x8000000" s)
    ;; No undefined named symbols in the final closed image.
    (for ([sym (in-list (regexp-split #rx"Symbol \\{" s))])
      (when (and (regexp-match? #rx"Section: Undefined" sym)
                 (regexp-match? #rx"Name: [^ (\\r\\n]" sym))
        (raise-user-error 'cortex-m4-object "undefined symbol in linked ELF: ~a" sym)))
    (displayln s))
  (define (frame-check! object report)
    ;; Independent inventory comes from emitted ELF function symbols, not IR.
    (define symbols (capture! readobj "--symbols" object))
    (define expected
      (for/list ([sym (in-list (cdr (regexp-split #rx"Symbol \\{" symbols)))]
                 #:when (and (regexp-match? #rx"Type: Function" sym)
                             (not (regexp-match? #rx"Section: Undefined" sym))))
        (define name (regexp-match #px"Name: ([A-Za-z_][A-Za-z0-9_.]*)[[:space:]]" sym))
        (unless name (error 'cortex-m4-object "unsupported function symbol: ~a" sym))
        (cadr name)))
    (unless (member "kiln_entry" expected)
      (error 'cortex-m4-object "missing entry in native inventory"))
    (define frames (parse-stack-usage (file->string report)))
    (define verified (require-static-frames frames expected))
    (define (rejects? rows)
      (with-handlers ([exn:fail:contract? (lambda (_) #t)])
        (require-static-frames rows expected)
        #f))
    (unless (and (rejects? (cdr frames))
                 (rejects? (cons (native-frame "unexpected_helper" 0 "static") frames))
                 (rejects? (cons (native-frame (native-frame-symbol (car frames)) 0 "dynamic")
                                 (cdr frames))))
      (error 'cortex-m4-object "invalid frame evidence accepted"))
    (for ([name (in-list (sort (hash-keys verified) string<?))])
      (displayln (list 'native-static-frame name (hash-ref verified name)))))
  (dynamic-wind void
    (lambda ()
      (for ([exe (in-list (list opt clang lld readobj))]) (run! exe "--version"))
      (define source (write! "entry.rkt"
        "#lang racket/base\n(define (main) (add 40 2))\n(define (add a b) (+ a b))\n"))
      (define compiled (compile-trusted-source source))
      ;; Ask Clang for the canonical triple and layout for this exact CPU/ABI.
      (define probe (write! "layout.c" "int kiln_layout_probe;\n"))
      (define layout-file (build-path dir "layout.ll"))
      (apply run! clang (append target-flags (list "-S" "-emit-llvm" probe "-o" layout-file)))
      (define layout-text (file->string layout-file))
      (define triple (regexp-match #rx"target triple = \"[^\"]+\"" layout-text))
      (define layout (regexp-match #rx"target datalayout = \"[^\"]+\"" layout-text))
      (unless (and triple layout) (raise-user-error 'cortex-m4-object "missing target metadata"))
      (need #rx"thumbv7em" (car triple))
      (need #rx"p:32:32" (car layout))
      (define ir (write! "entry.ll"
        (string-append (car layout) "\n" (car triple) "\n\n" (source-compilation-llvm compiled))))
      (run! opt "-passes=verify" "-disable-output" ir)
      ;; Synthetic experiment memory map only. Not a bootable firmware.
      (define script (write! "experiment.ld"
        (string-append
         "ENTRY(kiln_entry)\n"
         "MEMORY { FLASH (rx) : ORIGIN = 0x08000000, LENGTH = 16K }\n"
         "SECTIONS { .text : { *(.text .text.*) } > FLASH\n"
         " .ARM.exidx : { *(.ARM.exidx*) } > FLASH\n"
         " .rodata : { *(.rodata .rodata.*) } > FLASH }\n"
         "ASSERT(SIZEOF(.text) > 0, \"empty text\")\n")))
      (for ([level (in-list '("-O0" "-O2"))])
        (define object (build-path dir (string-append level ".o")))
        (define elf (build-path dir (string-append level ".elf")))
        (define map-file (build-path dir (string-append level ".map")))
        (apply run! clang (append target-flags (list level "-ffreestanding" "-fstack-usage" "-c" ir "-o" object)))
        (frame-check! object (path-replace-extension object #".su"))
        (arm-headers! object)
        (run! lld "--no-undefined" "--fatal-warnings" "-T" script "-Map" map-file object "-o" elf)
        (link-check! elf)
        (need #rx"kiln_entry" (file->string map-file)))
      ;; Seed a genuinely unresolved symbol; link must fail.
      (define bad (write! "bad.ll"
        (string-append (car layout) "\n" (car triple)
                       "\ndeclare i32 @kiln_missing()\ndefine i32 @kiln_entry() { entry: %v = call i32 @kiln_missing()\n ret i32 %v }\n")))
      (define bad-obj (build-path dir "bad.o"))
      (define bad-elf (build-path dir "bad.elf"))
      (apply run! clang (append target-flags (list "-c" bad "-o" bad-obj)))
      (when (system* lld "--no-undefined" "-T" script bad-obj "-o" bad-elf)
        (raise-user-error 'cortex-m4-object "link accepted missing symbol"))
      (when (file-exists? bad-elf)
        (raise-user-error 'cortex-m4-object "failed link left ELF"))
      (displayln "Cortex-M4 cross-object/link checks passed (no device execution)."))
    (lambda () (delete-directory/files dir))))
