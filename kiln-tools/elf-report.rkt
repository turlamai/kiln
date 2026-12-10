#lang racket/base
(require racket/file "../kiln-analysis/elf-resources.rkt")
(provide elf-report-capabilities report-elf-resources)
(define (elf-report-capabilities)
  (hasheq 'schema_version 1 'operation "capabilities" 'status "ok"
          'maturity "experimental" 'operations '("capabilities" "elf-resources")
          'elf_format "ELF32-little-endian-ARM-executable"
          'explicit_regions_required #t 'hardware_operations #f 'writes_artifacts #f))
(define (failure status code)
  (hasheq 'schema_version 1 'operation "elf-resources" 'status status
          'diagnostics (list (hasheq 'code code 'severity "error"))))
(define (report-elf-resources path regions)
  (cond
    [(not (and (path-string? path) (list? regions) (pair? regions)
               (andmap memory-region? regions)))
     (failure "invalid_request" "KILN_INVALID_REQUEST")]
    [else
     (with-handlers ([exn:fail:filesystem? (lambda (_) (failure "failed" "KILN_ELF_IO"))]
                     [exn:fail:contract? (lambda (_) (failure "rejected" "KILN_ELF_OR_REGION_INVALID"))]
                     [exn:fail? (lambda (_) (failure "failed" "KILN_ELF_ANALYSIS_FAILED"))])
       (define usage (account-load-regions (parse-arm-elf-loads (file->bytes path)) regions))
       (hasheq 'schema_version 1 'operation "elf-resources" 'status "ok"
               'scope "elf-load-region-accounting"
               'regions
               (for/list ([u (in-list usage)])
                 (hasheq 'name (symbol->string (region-usage-name u))
                         'load_bytes (region-usage-load-bytes u)
                         'runtime_bytes (region-usage-run-bytes u)
                         'occupied_bytes (region-usage-occupied-bytes u)
                         'high_water_bytes (region-usage-high-water-bytes u)
                         'capacity_bytes (region-usage-capacity u)))
               'native_stack_bytes 'null 'stack_reservation_bytes 'null
               'diagnostics '()))]))
