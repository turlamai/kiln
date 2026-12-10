# 实验性 ELF JSON 资源报告

[English](elf-resources.md)

在仓库根目录执行 `racket kiln-tools/elf-report-cli.rkt capabilities` 查看能力，或执行 `racket kiln-tools/elf-report-cli.rkt elf-resources firmware.elf flash 0x08000000 16384 ram 0x20000000 3584`。内存区域按名称、起始地址、容量三元组传入；示例是实验布局，不是实际板卡配置。API `report-elf-resources` 复用 ELF 分析模块。JSON 区分加载、运行、并集占用、最高地址偏移及容量字节数。未验证的栈占用与栈预留返回 null。退出码 0 成功、1 拒绝或失败、2 无效请求。只读分析，不执行固件、不写产物。
