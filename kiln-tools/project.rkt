#lang racket/base
(require racket/file racket/path json)
(provide new-project)
;; Explicit destination only. Never overwrite an existing directory or file.
;; The manifest is experimental and currently informational.
(define (new-project destination)
  (define (result status code)
    (hasheq 'schema_version 1 'operation "new" 'status status
            'diagnostics (if code (list (hasheq 'code code 'severity "error")) '())))
  (cond
    [(not (path-string? destination)) (result "invalid_request" "KILN_INVALID_REQUEST")]
    [else
     (with-handlers ([exn:fail:filesystem? (lambda (_) (result "failed" "KILN_PROJECT_IO"))]
                     [exn:fail? (lambda (_) (result "failed" "KILN_PROJECT_CREATION_FAILED"))])
       (define dir (path->complete-path destination))
       (cond
         [(or (file-exists? dir) (directory-exists? dir) (link-exists? dir))
          (result "rejected" "KILN_PROJECT_EXISTS")]
         [else
          ;; Atomic directory creation is the ownership boundary.
          ;; A concurrent creator causes failure, not cleanup of its files.
          (make-directory dir)
          ;; No automatic recursive deletion on partial failure: preserve user data.
          (call-with-output-file (build-path dir "main.rkt")
            (lambda (out)
              (display "#lang racket/base\n(define (main) (+ 40 2))\n" out))
            #:exists 'error)
          (call-with-output-file (build-path dir "kiln.json")
            (lambda (out)
              (write-json (hasheq 'schema_version 1 'source "main.rkt"
                                  'entry "main" 'integer_width 32
                                  'target "unconfigured") out)
              (newline out))
            #:exists 'error)
          (hash-set* (result "ok" #f)
                     'directory (path->string dir)
                     'files '("main.rkt" "kiln.json"))]))]))
