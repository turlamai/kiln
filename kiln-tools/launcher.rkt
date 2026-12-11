#lang racket/base
(require "kiln-cli.rkt")
(exit (run-kiln-cli (current-command-line-arguments)))
