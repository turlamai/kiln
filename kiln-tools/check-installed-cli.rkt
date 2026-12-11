#lang racket/base
(require racket/system racket/port json)
(module+ main
  (define launcher (or (find-executable-path "kiln")
                       (raise-user-error 'check-installed-cli "kiln launcher not on PATH")))
  (define out (open-output-string))
  (unless (parameterize ([current-output-port out]) (system* launcher "capabilities" "--json"))
    (error 'check-installed-cli "installed launcher failed"))
  (define result (string->jsexpr (get-output-string out)))
  (unless (and (equal? (hash-ref result 'schema_version) 1)
               (equal? (hash-ref result 'status) "ok")
               (member "doctor" (hash-ref result 'operations)))
    (error 'check-installed-cli "unexpected capabilities envelope"))
  (displayln "Installed kiln launcher smoke test passed."))
