#lang racket/base
(require "elf-functions.rkt" "objdump-thumb.rkt" "thumb-calls.rkt")
(provide compare-elf-thumb-listing)
;; Cross-check printed halfwords against actual executable section bytes.
;; The decoder's interpretation of those bytes remains a trust assumption.
(define (compare-elf-thumb-listing data listing)
  (define images (read-arm-function-images data))
  (define evidence (parse-thumb-objdump/evidence listing (map function-image-extent images)))
  (for ([image (in-list images)])
    (define name (function-extent-symbol (function-image-extent image)))
    (unless (bytes=? (function-image-bytes image)
                     (hash-ref (decoded-listing-bytes-by-symbol evidence) name))
      (raise-arguments-error 'compare-elf-thumb-listing "disassembly bytes differ from ELF" "symbol" name)))
  (extract-restricted-thumb-calls (decoded-listing-functions evidence)))
