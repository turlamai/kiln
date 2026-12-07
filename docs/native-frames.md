# Experimental native frame evidence

Clang 20 provides -fstack-usage (see https://releases.llvm.org/20.1.0/tools/clang/docs/ClangCommandLineReference.html). This internal parser accepts tab-separated .su rows for generated C-compatible symbols. It rejects malformed sizes, duplicates, unknown qualifiers, empty reports, dynamic stack usage and incomplete or unexpected symbol inventories at the static-evidence gate.

A static frame entry is evidence for one machine function, not maximum firmware stack consumption. Independent emitted-symbol inventory, toolchain identity, actual machine-level calls, ABI, startup, interrupts and helpers remain separate obligations. Optimization can remove or inline semantic functions. Do not equate IR IDs with native symbols without evidence. Synthetic parser fixtures are not measured target frames. Integrating actual compiler .su output remains pending. No public API or qualified target claim.
