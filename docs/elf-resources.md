# Experimental ELF resource accounting

The internal ELF resource module accepts only ELF32 little-endian ARM executable files with ordinary program-header counts. It validates header bounds, PT_LOAD file/memory sizes, address overflow and alignment before accounting.

For an explicit nonoverlapping memory-region list, file-backed bytes are attributed to physical load addresses (p_paddr, under the bare-metal linker convention) and runtime memory to virtual addresses (p_vaddr). Zero-fill tails consume runtime memory but no load bytes. Each nonempty interval must fit entirely within one declared region. Union sizes prevent double counting; high-water distance exposes holes and alignment gaps. Reports distinguish load bytes, run bytes, occupied union bytes, high-water distance and region capacity.

This is occupancy accounting, not a loader, complete ELF validator, or proof of safe overlapping mappings. It does not infer stack reservation, heap, interrupt stack, peripheral addresses, or board identity. Linker reservations must be accounted separately. Current fixtures are synthetic parser regressions; integration against actual LLVM/LLD outputs remains a separate acceptance step. No qualified hardware claim or stable public API.
