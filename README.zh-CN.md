<p align="center">
  <img src="docs/images/hero.zh.svg" width="100%" alt="Herdr Picker，一个 Tern 插件：按 ⌘⇧H，按 agent 状态挑一个 herdr-core 窗格，它会在你所在的窗格旁打开">
</p>

<p align="center"><a href="README.md">English</a> | 简体中文</p>

Herdr Picker 是一个用于 [herdr-core](https://herdr.dev)（`hc`）的 Tern 插件。按 **⌘⇧H**（Linux 和 Windows
上是 **Ctrl+Alt+H**），标签页上方会浮出一张卡片。**打开窗格** 按 herdr space 分组列出所有正在运行的 herdr-core
窗格，带每个 agent 的图标和状态；选中一个，它就会在你原来所在窗格的右侧打开（按 ⇧↵ 则开在下方），通过
`hc attach` 连接。

![打开窗格：按 herdr space 分组的所有 herdr-core 窗格，带 agent 图标和工作中、等待输入、已完成等状态](docs/images/pick.zh.jpg)

## 它能做什么

- **打开窗格**：连接到任意一个存活的 herdr-core 窗格。直接输入即可过滤，也可以只看 **Agent** 或 **终端**。
  已经在 Tern 里打开的窗格会直接获得焦点，不会再开一份。
- **新建 space**：浏览到某个文件夹，在那里新建一个 herdr space。
- **新建标签页**：给已有的 herdr space 加一个标签页。

新建 space 和新建标签页的最后一步会问新窗格运行什么：普通 shell，或主机上已安装的某个 agent CLI（Claude Code、
Codex、Gemini CLI、omp 以及另外 18 个）。

<p>
  <img src="docs/images/space.zh.jpg" width="49%" alt="新建 space：文件夹浏览器，列出“使用 ~/Codes”和其下的文件夹">
  <img src="docs/images/launch.zh.jpg" width="49%" alt="新 space 用什么打开：终端，或主机上找到的 agent CLI，比如 omp、Claude Code、Codex、Gemini CLI">
</p>

## 安装

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin
```

支持 macOS、Linux 和 Windows，需要 herdr-core 的 `hc`。在连接到远程 Tern 主机的窗口里使用时，两台机器都要安装：
[在远程主机上](plugin/README.zh-CN.md#在远程主机上)。

快捷键、每一步的用法、远程主机、手机和限制：[plugin/README.zh-CN.md](plugin/README.zh-CN.md)。

## 开发

`plugin/` 是 Tern 安装的插件包；测试、类型和文档都放在它外面。

```sh
git config core.hooksPath .githooks   # 每个克隆执行一次：pre-commit 钩子会跑 tests/check.sh
tests/check.sh                        # 钩子和 CI 跑的全部检查
tests/run.sh tests/paths.test.luau    # 只跑一个测试文件
```

测试用 [Luau](https://luau.org) 命令行运行（`brew install luau`）；`tests/check.sh` 还会用
[luau-lsp](https://github.com/JohnnyMorganz/luau-lsp/releases) 对照 `types/` 里 Tern 的 API 类型检查 `plugin/`
（用 `tern plugin types types` 更新）。`plugin/` 里的共享模块是接收 `tern` 的工厂函数，所以测试可以传入替身来加载它：
[docs/adr/0002-shared-modules-take-tern.md](docs/adr/0002-shared-modules-take-tern.md)（英文）。如果暂存了
`README.md` 却没有暂存对应的 `README.zh-CN.md`，钩子也会拒绝提交。

在真实环境里试改动：`scripts/install-on.sh <ssh 主机>` 把当前检出装到一台 Linux、macOS 或 Windows 测试机上，
`tests/probe-tern-ls.sh` 显示当前会话的 block 各自读回成哪个 Terminal。

[`docs/`](docs/) 里是 Tern 插件 API 的调研结论、调研笔记和决策记录，[`GLOSSARY.md`](GLOSSARY.md) 是代码和文档里用到的术语（均为英文）。

## 许可证

[MIT](LICENSE)
