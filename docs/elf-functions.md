# Experimental ELF function inventory

`read-arm-function-extents` reads the static symbol table of a restricted little-endian ELF32 ARM executable. Only sized Thumb STT_FUNC entries in executable file-backed sections are admitted. It rejects undefined functions, aliases with overlapping extents, unsupported indexes, duplicate names and malformed bounds. The resulting extents feed the restricted objdump adapter. It does not establish executable segment coverage, decode instructions, verify return-address integrity or prove whole-firmware stack safety. Synthetic fixtures only; actual LLVM integration remains pending.

`compare-elf-thumb-listing` now compares all printed instruction halfwords (converted to little-endian bytes) against each function's exact file-backed section slice. A byte mismatch rejects the listing. This confirms printed byte agreement, not the correctness of disassembly mnemonics or operands; real LLVM format integration remains pending.
