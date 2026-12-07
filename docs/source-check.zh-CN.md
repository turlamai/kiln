# 实验性源码检查

[English](source-check.md)

在仓库根目录安装文档规定的 Racket 依赖后运行：

```sh
racket kiln-tools/source-check-cli.rkt capabilities
racket kiln-tools/source-check-cli.rkt check main.rkt
racket kiln-tools/source-check-cli.rkt check main.rkt main 32
```

使用可信普通 Racket 源码，包含零参数入口，例如 `#lang racket/base` 和 `(define (main) (+ 40 2))`。检查复用现有编译器，不写出 LLVM 产物。官方展开器可执行任意宿主代码；这不是沙箱，不适用于不可信上传文件。可信展开代码可能产生副作用。CLI 不调用硬件。

实验性 JSON 包含 schema_version 1、operation 和 status。退出码 0 表示 ok，2 表示 invalid_request，1 表示 failed 或 rejected。诊断编号目前区分无效请求、文件系统失败、语法失败及通用编译失败；通用失败不等于语义不支持。尚无精确源码位置或稳定公共兼容性承诺。当前 Racket 输出端口被抑制，但任意可信代码可绕过端口。不代表硬件或固件已验证。

成功的检查包含 `resources`：语义入口 ID、可达及不可达函数 ID、最大活跃函数数量和见证路径 ID。这是经过验证的语义调用图，而非机器栈深度。没有实际目标证据时，原生栈、Flash、RAM 字节数均为 JSON null。函数 ID 仅在本次编译中有效，不是稳定外部标识符。
