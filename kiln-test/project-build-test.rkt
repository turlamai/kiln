#lang racket/base
(module+ test
  (require rackunit racket/file "../kiln-tools/project.rkt" "../kiln-tools/project-build.rkt")
  (define root (make-temporary-file "kiln-build-test-~a" 'directory))
  (dynamic-wind void
    (lambda ()
      (define project (build-path root "hello"))
      (check-equal? (hash-ref (new-project project) 'status) "ok")
      (define elf (build-path root "firmware.elf"))
      (define r (build-project project elf #:resolve (lambda (_) #f)))
      (check-equal? (hash-ref r 'status) "failed")
      (check-equal? (hash-ref (car (hash-ref r 'diagnostics)) 'code) "KILN_TOOL_MISSING")
      (check-false (file-exists? elf))
      (display-to-file "preserve" elf)
      (check-equal? (hash-ref (build-project project elf) 'status) "rejected")
      (check-equal? (file->string elf) "preserve"))
    (lambda () (delete-directory/files root))))
