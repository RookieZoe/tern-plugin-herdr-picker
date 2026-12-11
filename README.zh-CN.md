# Herdr Picker

[English](README.md) | 简体中文

一个用于 [herdr-core](https://herdr.dev)（`hc`）的 Tern 插件：挑选一个正在运行的 herdr-core 窗格、新建一个
herdr space，或者给某个 space 加一个标签页，然后在 Tern 的 block 里打开它。

![Open a pane：按 herdr space 分组的所有 herdr-core 窗格，带 agent 的图标和状态](docs/images/showcase-agents.zh.jpg)

![New space 与 New tab：在某个文件夹里新建 herdr space，或给某个 space 加一个标签页](docs/images/showcase-space-tab.zh.jpg)

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin
```

在连接到远程 Tern 主机的窗口里使用时，两台机器都要安装：[在远程主机上](plugin/README.zh-CN.md#在远程主机上)。

用法、环境要求和限制：[plugin/README.zh-CN.md](plugin/README.zh-CN.md)。

## 仓库结构

- `plugin/`：插件包，也是 Tern 唯一会安装的文件夹。
- `docs/`：Tern 插件 API 的调研结论、各项调研笔记（`docs/research/`）和决策记录（英文）。
- `tests/`：插件共享模块的 Luau 测试，放在插件包之外。
- `GLOSSARY.md`：代码和文档里用到的术语（英文）。

## 开发

测试用 [Luau](https://luau.org) 命令行运行（`brew install luau`）：

```sh
tests/run.sh                          # 先跑全部 tests/*.test.luau，再跑 tests/*.test.sh
tests/run.sh tests/tern_stub.test.luau
```

`plugin/` 里的共享模块是一个工厂函数：接收 `tern`，返回模块本身。`host.luau` 用
`require("./x")(tern)` 加载它，测试用 `require("../plugin/x")(stub({ os = "windows" }))`，
其中 `stub` 是 `tests/lib/tern_stub.luau` 提供的替身（`runtime.os`、`getenv`、`json`）。
原因见 [docs/adr/0002-shared-modules-take-tern.md](docs/adr/0002-shared-modules-take-tern.md)（英文）。

`luau-analyze tests/lib/*.luau tests/fixtures/*.luau tests/*.test.luau` 可以对测试做类型检查。
它查不了 `host.luau` 和 `window.luau`：luau 0.749 还没有加载 `tern.d.luau` 的选项，这两个文件请用 luau-lsp 检查。

## 许可证

[MIT](LICENSE)
