#lang racket/base
(require racket/list racket/string racket/match "thumb-calls.rkt")
(provide (struct-out function-extent) parse-thumb-objdump parse-thumb-objdump/evidence)
(struct decoded-listing (functions bytes-by-symbol) #:transparent)
(provide (struct-out decoded-listing))
;; LLVM objdump -d --show-raw-insn --print-imm-hex, restricted textual format.
;; Extents must come from an independent ELF symbol inventory.
(struct function-extent (symbol start size) #:transparent)
(define (bad msg v) (raise-arguments-error 'parse-thumb-objdump msg "value" v))
(define (hex s) (string->number s 16))
(define (operand s)
  (cond [(regexp-match #px"^#(-?)(?:0x([0-9a-fA-F]+)|([0-9]+))$" s)
         => (lambda (m) (* (if (equal? (cadr m) "-") -1 1)
                           (if (caddr m) (hex (caddr m)) (string->number (cadddr m)))))]
        [(regexp-match? #px"^(r[0-9]+|lr)$" s) s]
        [else (bad "unsupported operand" s)]))
(define branch-ops '(bl b beq bne bge blt bgt ble bhi bls bhs blo bcs bcc))
(define (operands op args)
  (cond [(memq op branch-ops)
         (define m (regexp-match #px"^0x([0-9a-fA-F]+)(?:[ ]+<[^>]+>)?$" args))
         (unless m (bad "expected absolute branch target" args))
         (list (hex (cadr m)))]
        [(string=? args "") '()]
        [else (map (lambda (s) (operand (string-trim s))) (string-split args "," #:trim? #f))]))
(define (parse-thumb-objdump listing extents)
  (decoded-listing-functions (parse-thumb-objdump/evidence listing extents)))
(define (parse-thumb-objdump/evidence listing extents)
  (unless (and (string? listing) (list? extents) (pair? extents)
               (andmap function-extent? extents))
    (bad "expected listing and independent function extents" extents))
  (define table (make-hash))
  (for ([e (in-list extents)])
    (define name (function-extent-symbol e))
    (unless (and (string? name) (exact-nonnegative-integer? (function-extent-start e))
                 (exact-positive-integer? (function-extent-size e))
                 (not (hash-has-key? table name)))
      (bad "invalid or duplicate function extent" e))
    (hash-set! table name e))
  (define rows (make-hash))
  (define encodings (make-hash))
  (define current #f)
  (for ([raw (in-list (string-split listing "\n" #:trim? #f))])
    (define line (string-trim raw))
    (cond
      [(or (equal? line "") (regexp-match? #px"^.*: +file format elf32-littlearm$" line)
           (regexp-match? #px"^Disassembly of section [^:]+:$" line))
       (set! current #f)]
      [(regexp-match #px"^([0-9a-fA-F]+) <([^>]+)>:$" line)
       => (lambda (m)
            (define name (caddr m))
            (define e (hash-ref table name #f))
            (unless (and e (= (hex (cadr m)) (function-extent-start e))
                         (not (hash-has-key? rows name)))
              (bad "unexpected function header" line))
            (hash-set! rows name '())
            (hash-set! encodings name '())
            (set! current name))]
      [(regexp-match #px"^([0-9a-fA-F]+):[[:space:]]+((?:[0-9a-fA-F]{4}[[:space:]]+){1,2})([a-z][a-z0-9.]*)(?:[[:space:]]+(.*))?$" line)
       => (lambda (m)
            (unless current (bad "instruction outside function" line))
            (define words (string-split (string-trim (caddr m))))
            (define op (string->symbol (regexp-replace #px"[.][wn]$" (cadddr m) "")))
            (define i (thumb-instruction (hex (cadr m)) (* 2 (length words))
                                         op (operands op (or (list-ref m 4) ""))))
            (hash-update! rows current (lambda (xs) (cons i xs)))
            (hash-update! encodings current
                          (lambda (xs)
                            (cons (apply bytes-append
                                         (map (lambda (word) (integer->integer-bytes (hex word) 2 #f #f)) words))
                                  xs))))]
      [else (bad "unrecognized disassembly line" line)]))
  (define result
    (for/list ([e (in-list extents)])
      (define name (function-extent-symbol e))
      (unless (hash-has-key? rows name) (bad "missing function listing" name))
      (thumb-function name (function-extent-start e) (function-extent-size e)
                      (reverse (hash-ref rows name)))))
  ;; Verify coverage and supported transfer semantics before returning records.
  (extract-restricted-thumb-calls result)
  (decoded-listing result
                   (for/hash ([(name chunks) (in-hash encodings)])
                     (values name (bytes->immutable-bytes (apply bytes-append (reverse chunks)))))))
