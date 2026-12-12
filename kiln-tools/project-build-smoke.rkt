#lang racket/base
(require racket/file "project.rkt" "project-build.rkt")
(module+ main
  (define root (make-temporary-file "kiln-build-smoke-~a" 'directory))
  (dynamic-wind void
    (lambda ()
      (define project (build-path root "hello"))
      (unless (equal? (hash-ref (new-project project) 'status) "ok") (error 'smoke "new failed"))
      (define elf (build-path root "firmware.elf"))
      (define report (build-project project elf))
      (unless (and (equal? (hash-ref report 'status) "ok")
                   (file-exists? elf)
                   (equal? (hash-ref (hash-ref report 'resources) 'stack_reservation_bytes) 512))
        (error 'smoke "build failed: ~a" report))
      (define before (file->bytes elf))
      (unless (and (equal? (hash-ref (build-project project elf) 'status) "rejected")
                   (equal? before (file->bytes elf)))
        (error 'smoke "overwrite guard failed")))
    (lambda () (delete-directory/files root))))
