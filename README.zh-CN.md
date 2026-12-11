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
- `types/`：Tern 插件 API 的类型定义（用 `tern plugin types types` 更新）。
- `scripts/`：开发用的辅助脚本。
- `GLOSSARY.md`：代码和文档里用到的术语（英文）。

## 开发

测试用 [Luau](https://luau.org) 命令行运行（`brew install luau`）：

```sh
tests/run.sh                          # 先跑全部 tests/*.test.luau，再跑 tests/*.test.sh
tests/run.sh tests/tern_stub.test.luau
```

`plugin/` 里的共享模块是一个工厂函数：接收 `tern`，返回模块本身。`host.luau` 用
`require("./x")(tern)` 加载它，测试用 `require("../plugin/x")(stub({ os = "windows" }))`，
其中 `stub` 是 `tests/lib/tern_stub.luau` 提供的替身（`runtime.os`、`getenv`、`json`、`i18n.t`、`fs.exists`、`fs.list`）。
Herdr 块的每个模式也是这样一个模块，即 `mode_<name>.luau`；它还接收由 host.luau 执行的 Host 动作，
所以测试用一个假的 Host 来构建它（`tests/modes.test.luau`）。
原因见 [docs/adr/0002-shared-modules-take-tern.md](docs/adr/0002-shared-modules-take-tern.md)（英文）。

`tests/check.sh` 会跑 pre-commit 钩子和 CI 跑的全部检查：测试、对测试跑 `luau-analyze`、每个 `.luau`
文件都以 `--!strict` 开头、`plugin/` 里只放插件包的文件。每个克隆执行一次
`git config core.hooksPath .githooks` 即可启用钩子；如果只暂存了 `README.md` 而没有暂存对应的
`README.zh-CN.md`，钩子会拒绝提交。`luau-analyze` 加载不了 Tern 的 API 类型，所以
`tests/typecheck-plugin.sh` 用 [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp/releases)
对照 `types/tern.d.luau` 检查 `plugin/`，只有出现 `tests/luau-lsp-baseline.txt` 之外的错误才算失败
（错误修掉后，用 `--baseline` 重写这个文件）。

在真实环境里试改动：

```sh
tests/probe-tern-ls.sh               # 看当前会话的 block 各自读回成哪个 Terminal
scripts/install-on.sh <ssh 主机>     # 把当前检出装到一台 Linux、macOS 或 Windows 测试机上
```

## 许可证

[MIT](LICENSE)
