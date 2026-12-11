#lang racket/base
(require racket/system racket/port racket/list setup/dirs json)
(module+ main
  ;; Package setup can install launchers in a user-specific executable
  ;; directory not exported by the CI shell. Verify the actual installed
  ;; launcher, not a repository script or an unrelated PATH executable.
  (define executable-name (if (eq? (system-type 'os) 'windows) "kiln.exe" "kiln"))
  (define candidates
    (remove-duplicates
     (filter values
             (list (find-user-console-bin-dir) (find-console-bin-dir)))))
  (define launcher
    (for/or ([dir (in-list candidates)])
      (define candidate (build-path dir executable-name))
      (and (file-exists? candidate) candidate)))
  (unless launcher
    (raise-user-error 'check-installed-cli
                      "installed kiln launcher missing in Racket console directories: ~a"
                      candidates))
  (displayln (format "Testing installed launcher: ~a" launcher))
  (define out (open-output-string))
  (unless (parameterize ([current-output-port out]) (system* launcher "capabilities" "--json"))
    (error 'check-installed-cli "installed launcher failed"))
  (define result (string->jsexpr (get-output-string out)))
  (unless (and (equal? (hash-ref result 'schema_version) 1)
               (equal? (hash-ref result 'status) "ok")
               (member "doctor" (hash-ref result 'operations)))
    (error 'check-installed-cli "unexpected capabilities envelope"))
  (displayln "Installed kiln launcher smoke test passed."))
