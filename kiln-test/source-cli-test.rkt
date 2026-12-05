#lang racket/base
(module+ test
  (require rackunit racket/file "../kiln-tools/source-cli.rkt")
  (define dir (make-temporary-file "kiln-cli-~a" 'directory))
  (dynamic-wind void
    (lambda ()
      (define source (build-path dir "source.rkt"))
      (define output (build-path dir "out.ll"))
      (display-to-file "#lang racket/base\n(define (start) 42)\n" source)
      (define args (vector "--entry" "start" "--width" "8" "-o" (path->string output) (path->string source)))
      (run-source-cli args)
      (define first (file->string output))
      (check-regexp-match #rx"define i8 @kiln_entry" first)
      (check-exn exn:fail:filesystem? (lambda () (run-source-cli args)))
      (check-equal? (file->string output) first)
      (check-exn exn:fail:contract? (lambda () (run-source-cli (vector (path->string source))))))
    (lambda () (delete-directory/files dir))))
