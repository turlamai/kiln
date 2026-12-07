#lang racket/base
(module+ test
  (require rackunit "../kiln-analysis/native-frames.rkt")
  (define sample "C:\\work\\main.c:12:kiln_fn_0\t16\tstatic\r\nmain.ll:0:kiln_entry\t8\tstatic\n")
  (define rows (parse-stack-usage sample))
  (check-equal? (map native-frame-symbol rows) '("kiln_entry" "kiln_fn_0"))
  (check-equal? (require-static-frames rows '("kiln_fn_0" "kiln_entry"))
                (hash "kiln_fn_0" 16 "kiln_entry" 8))
  (check-equal? (parse-stack-usage "kiln_entry\t0\tstatic\n")
                (list (native-frame "kiln_entry" 0 "static")))
  (for ([bad (in-list '("" "main\t-1\tstatic" "main\t2.5\tstatic"
                        "main\t8\tunknown" "main 8 static"
                        "main\t8\tstatic\nmain\t9\tstatic"))])
    (check-exn exn:fail:contract? (lambda () (parse-stack-usage bad))))
  (for ([expected (in-list '(("kiln_entry") ("kiln_entry" "kiln_fn_0" "helper")
                             ("kiln_entry" "kiln_entry") ()))])
    (check-exn exn:fail:contract? (lambda () (require-static-frames rows expected))))
  (for ([kind (in-list '("dynamic" "dynamic,bounded"))])
    (check-exn exn:fail:contract?
      (lambda () (require-static-frames
                  (parse-stack-usage (format "main\t8\t~a" kind)) '("main"))))))
