# Experimental semantic resource reports

The internal resource-report module verifies a closed function graph before computing reachable and unreachable functions, conservative maximum active semantic function depth, and a deterministic witness path. Both arms of a conditional are included even when one is unreachable at runtime. Disconnected invalid functions still reject the module.

The separate assumed-stack operation sums caller-supplied nonnegative frame sizes along the heaviest path and compares the result with a budget. It requires exactly one assumption per reachable function. This is arithmetic on assumptions, not a native stack proof. It excludes the external wrapper, startup, interrupt nesting, compiler-generated helpers, ABI spills and any other native behavior not represented in those assumptions. Native call graph and frame evidence must be established independently before any device stack limit is claimed.

The internal API is experimental. It is reusable by a future JSON report without parsing human output. No stable CLI, physical target qualification or measured Flash/RAM figures are claimed.
