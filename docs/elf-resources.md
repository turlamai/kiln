# Experimental ELF resource accounting

The internal ELF resource module accepts only ELF32 little-endian ARM executable files with ordinary program-header counts. It validates header bounds, PT_LOAD file/memory sizes, address overflow and alignment before accounting.

For an explicit nonoverlapping memory-region list, file-backed bytes are attributed to physical load addresses (p_paddr, under the bare-metal linker convention) and runtime memory to virtual addresses (p_vaddr). Zero-fill tails consume runtime memory but no load bytes. Each nonempty interval must fit entirely within one declared region. Union sizes prevent double counting; high-water distance exposes holes and alignment gaps. Reports distinguish load bytes, run bytes, occupied union bytes, high-water distance and region capacity.

This is occupancy accounting, not a loader, complete ELF validator, or proof of safe overlapping mappings. It does not infer stack reservation, heap, interrupt stack, peripheral addresses, or board identity. Linker reservations must be accounted separately. Current fixtures are synthetic parser regressions; integration against actual LLVM/LLD outputs remains a separate acceptance step. No qualified hardware claim or stable public API.

## Real ELF integration regression

The existing Cortex-M4 startup experiment now accounts the actual O0/O2 linked ELF using the synthetic 16 KiB flash and 4 KiB RAM layout. The usable static RAM region excludes the 512-byte reserved stack. The test checks initialized data load and runtime placement, zero-fill memory, and rejection of the same ELF against a one-byte flash budget. Execution of this integration remains subject to CI; the reservation is not measured stack consumption.

## Machine-readable report

Run `racket kiln-tools/elf-report-cli.rkt capabilities` or `racket kiln-tools/elf-report-cli.rkt elf-resources firmware.elf flash 0x08000000 16384 ram 0x20000000 3584`. Region arguments are repeated name/start/capacity triples; decimal and hexadecimal addresses are accepted. These example regions are synthetic, not a board configuration. The reusable `report-elf-resources` API accepts a path and memory-region records. JSON schema version 1 distinguishes load/runtime/union/high-water/capacity bytes per region. Unknown native stack and reservation are null. Exit codes: 0 ok, 1 rejected or failed, 2 invalid request. No firmware execution or artifact writes.

[中文使用说明](elf-report.zh-CN.md)
