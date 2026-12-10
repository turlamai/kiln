#lang racket/base
(require racket/system)
(provide doctor-report)
;; Read-only discovery. Presence is not toolchain qualification.
(define (doctor-report #:resolve [resolve find-executable-path])
  (define specs '(("opt" "opt-20") ("clang" "clang-20")
                  ("lld" "ld.lld-20") ("readobj" "llvm-readobj-20")
                  ("objdump" "llvm-objdump-20") ("qemu" "qemu-system-arm")))
  (define tools
    (for/list ([spec (in-list specs)])
      (define path (resolve (cadr spec)))
      (hasheq 'id (car spec) 'command (cadr spec)
              'available (and path #t)
              'path (cond [(path? path) (path->string path)]
                          [(string? path) path]
                          [else 'null])
              'version_verified #f
              'required_for_native_experiment (not (equal? (car spec) "qemu")))))
  (hasheq 'schema_version 1 'operation "doctor" 'status "ok"
          'racket_version (version) 'host_os (symbol->string (system-type 'os))
          'tools tools
          'native_tools_present
          (andmap (lambda (t) (or (not (hash-ref t 'required_for_native_experiment))
                                 (hash-ref t 'available))) tools)
          'qualification "not_verified"
          'hardware_operations #f 'diagnostics '()))
