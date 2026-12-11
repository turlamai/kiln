# Experimental LLVM Thumb disassembly adapter

`parse-thumb-objdump` accepts a restricted textual format with hexadecimal halfword encodings, absolute hexadecimal branch targets, and independently provided function extents. It rejects unexpected headers, unknown lines, incomplete coverage, unsupported operands/transfers and nonlocal branches. The fixtures model LLVM objdump output; actual LLVM version/format compatibility is not yet established. Raw encodings are counted, not independently decoded or compared with ELF bytes. This adapter is not a firmware stack proof. Real tool invocation, ELF symbol extraction, executable byte comparison and supported prologue/epilogue expansion remain required.

## Real toolchain regression

Linux CI now invokes Clang, LLD and LLVM objdump 20 on a sized Cortex-M4 assembly leaf, checks its empty call inventory against actual ELF bytes, and rejects a changed printed encoding and an indirect branch fixture. This gate is pending execution; it is not compiled Racket or target execution evidence.

LLVM 20.1.8 CI rejected the GNU-style `--show-raw-insn` option. Use the LLVM default raw instruction display with `-d --print-imm-hex`; byte comparison remains mandatory. Actual output compatibility is still subject to the next gate.

CI run 48560428609 produced actual LLVM 20.1.8 halfwords and tab-delimited ELF header. The adapter now accepts horizontal spaces/tabs in that header while retaining exact elf32-littlearm matching. The observed leaf listing is preserved as a regression fixture with exact byte and call inventory assertions and a wrong-format rejection. Full real-tool acceptance remains pending.
