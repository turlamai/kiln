#lang racket/base
(module+ test
  (require rackunit racket/string "../kiln-analysis/objdump-thumb.rkt"
           "../kiln-analysis/thumb-calls.rkt" "../kiln-analysis/native-stack.rkt")
  (define extents (list (function-extent "entry" #x1000 6)
                        (function-extent "leaf" #x1010 4)))
  (define listing (string-append "sample.elf: file format elf32-littlearm\n\n"
                                 "Disassembly of section .text:\n\n"
                                 "00001000 <entry>:\n"
                                 " 1000: f000 f806 bl 0x1010 <leaf>\n"
                                 " 1004: 4770 bx lr\n\n"
                                 "00001010 <leaf>:\n"
                                 " 1010: 202a movs r0, #0x2a\n"
                                 " 1012: 4770 bx lr\n"))
  (check-equal? (extract-restricted-thumb-calls (parse-thumb-objdump listing extents))
                (list (native-function-calls "entry" (list (native-call "leaf" 'direct)))
                      (native-function-calls "leaf" '())))
  ;; Exact LLVM 20.1.8 header and instruction spacing observed in CI.
  (define real-leaf
    (string-append "\n/var/tmp/kiln-disassembly/good.elf:\tfile format elf32-littlearm\n\n"
                   "Disassembly of section .text:\n\n"
                   "08000000 <kiln_entry>:\n"
                   " 8000000: 202a         \tmovs\tr0, #0x2a\n"
                   " 8000002: 4770         \tbx\tlr\n"))
  (define real-extents (list (function-extent "kiln_entry" #x08000000 4)))
  (define real-decoded (parse-thumb-objdump/evidence real-leaf real-extents))
  (check-equal? (hash-ref (decoded-listing-bytes-by-symbol real-decoded) "kiln_entry")
                (bytes #x2a #x20 #x70 #x47))
  (check-equal? (extract-restricted-thumb-calls (decoded-listing-functions real-decoded))
                (list (native-function-calls "kiln_entry" '())))
  (check-exn exn:fail:contract?
             (lambda () (parse-thumb-objdump
                         (string-replace real-leaf "elf32-littlearm" "elf64-x86-64")
                         real-extents)))
  (for ([pair (in-list '(("0x1010 <leaf>" "0x1012 <leaf+0x2>")
                         ("1004: 4770" "1006: 4770")
                         ("bx lr" "bx r0")
                         ("movs r0, #0x2a" "mov pc, r0")
                         ("00001010 <leaf>:" "00001012 <leaf>:")
                         ("00001010 <leaf>:" "00001010 <other>:")
                         ("1012: 4770 bx lr" "")
                         ("f000 f806" "f000")
                         ("202a movs" "202a unknown")))])
    (check-exn exn:fail:contract?
               (lambda () (parse-thumb-objdump (string-replace listing (car pair) (cadr pair)) extents))))
  (check-exn exn:fail:contract? (lambda () (parse-thumb-objdump listing (list (car extents)))))
  (check-exn exn:fail:contract? (lambda () (parse-thumb-objdump listing (cons (car extents) extents)))))
