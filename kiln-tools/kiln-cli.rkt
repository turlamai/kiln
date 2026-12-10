#lang racket/base
(require json racket/match "source-check.rkt" "elf-report.rkt"
         "source-check-cli.rkt" "elf-report-cli.rkt" "doctor.rkt")
(provide kiln-capabilities run-kiln-cli)
(define (kiln-capabilities)
  (hasheq 'schema_version 1 'operation "capabilities" 'status "ok"
          'maturity "experimental"
          'operations '("capabilities" "doctor" "check" "elf-resources")
          'source_check (source-check-capabilities)
          'elf_resources (elf-report-capabilities)
          'hardware_operations #f 'writes_artifacts #f))
(define (run-kiln-cli argv)
  (match (vector->list argv)
    [(or (list "capabilities") (list "capabilities" "--json"))
     (write-json (kiln-capabilities)) (newline) 0]
    [(or (list "doctor") (list "doctor" "--json"))
     (write-json (doctor-report)) (newline) 0]
    [(list* "check" rest)
     (run-source-check-cli (list->vector (cons "check" rest)))]
    [(list* "elf-resources" rest)
     (run-elf-report-cli (list->vector (cons "elf-resources" rest)))]
    [(or (list "--help") (list "help"))
     (displayln "Kiln experimental CLI: capabilities [--json] | doctor [--json] | check PATH [ENTRY WIDTH] | elf-resources ELF NAME START SIZE ...")
     (displayln "Check trusted Racket source only. No hardware operations. Reports are JSON.")
     0]
    [_ (write-json (hasheq 'schema_version 1 'operation "request" 'status "invalid_request"
                           'diagnostics (list (hasheq 'code "KILN_INVALID_REQUEST" 'severity "error"))))
       (newline) 2]))
(module+ main (exit (run-kiln-cli (current-command-line-arguments))))
