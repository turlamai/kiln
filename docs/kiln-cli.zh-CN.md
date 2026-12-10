# 实验性统一 CLI

[English](kiln-cli.md)

在仓库根目录运行 `racket kiln-tools/kiln-cli.rkt --help` 查看帮助，`racket kiln-tools/kiln-cli.rkt capabilities --json` 查询能力，`racket kiln-tools/kiln-cli.rkt check main.rkt` 检查可信源码，或 `racket kiln-tools/kiln-cli.rkt elf-resources firmware.elf flash 0x08000000 16384 ram 0x20000000 3584` 分析 ELF。地址与容量为实验示例。统一入口复用已有接口，保留报告与退出码；除帮助外输出单个 JSON 对象。可信源码展开可能执行宿主代码，不是沙箱；不刷写硬件、不执行固件、不生成产物。尚未安装独立 kiln 命令。
