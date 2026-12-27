<p align="center">
  <img src="docs/glint.svg" width="68" alt="微光岛的绿色像素小岛">
</p>
<h1 align="center">微光岛 · Glint Island</h1>
<p align="center">在 Mac 屏幕顶部看 Codex 和 Claude Code 的进度。</p>
<p align="center">
  <a href="https://weiambt.github.io/GlintIsland/">官网与交互演示</a> ·
  <a href="https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg">下载 DMG</a> ·
  <a href="https://github.com/weiambt/GlintIsland/releases/latest">更新记录和校验值</a> ·
  <a href="README.en.md">English</a>
</p>
<p align="center">
  <a href="https://github.com/weiambt/GlintIsland/actions/workflows/mac.yml"><img alt="macOS 构建" src="https://github.com/weiambt/GlintIsland/actions/workflows/mac.yml/badge.svg"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-24292f">
  <a href="LICENSE"><img alt="MIT 许可证" src="https://img.shields.io/badge/license-MIT-6bffc1"></a>
</p>

写代码时把长任务交给 Agent，移开鼠标继续工作。微光岛收起时显示活跃会话数，有待答时优先变橙，收到完成信号时自动弹出一张小卡片，显示会话标题和最多两行回复。卡片 5 秒后收起，移入鼠标即可查看这轮问答。若面板已打开，顶部会提示完成，保留当前页面。

<p align="center"><img width="580" src="docs/preview.png" alt="原生面板的合成示例，首屏显示 3 条会话和 Codex 已用额度，向下滚动查看更多"></p>

**免费开源。** 没有注册、订阅、授权码或会话数量解锁。原有 AI 服务的费用和额度仍由服务商决定。

## 安装

支持 macOS 14 及以上，提供 Apple 芯片与 Intel 通用包。主显示器有无刘海均可使用。

1. 在 [Releases](https://github.com/weiambt/GlintIsland/releases/latest) 下载 `GlintIsland.dmg` 和 `SHA256SUMS`。在同一目录运行 `shasum -a 256 -c SHA256SUMS`，确认输出 `GlintIsland.dmg: OK`。
2. 双击磁盘映像，将应用拖入「应用程序」后打开。微光岛常驻菜单栏，不显示 Dock 图标。若另一款灵动岛应用也停在屏幕顶端，建议先退出其中一个。
3. 本版使用本地临时签名，未经 Apple Developer ID 签名和公证。若 macOS 拦截，请先确认来源与校验值，再到「系统设置 → 隐私与安全性」选择「仍要打开」。也可以[从源码构建](#build)。

首次启动读取最近七天的本地会话。无需填入 API 密钥、安装 Hook 或授权辅助功能。点击右上角齿轮可以查看两个来源的读取状态、设置提醒声音和登录时启动。

## 操作

| 操作 | 效果 |
| --- | --- |
| 鼠标移入 / 移出主屏幕顶部 | 先轻微放大，停留约 0.21 秒弹出列表，首屏最多 3 条，滚动查看更多。离开约 0.34 秒自动收起 |
| 悬停或点击完成卡片 | 打开对应会话详情，点击可固定。静音时仍显示卡片，隐私模式下仅显示来源和状态 |
| `⌃ Control` + `⌥ Option` + `G` 或点击菜单栏图标 | 固定展开 / 收起 |
| 点击图钉 | 切换固定状态 |
| 右键菜单栏图标 | 打开设置 |
| 点击来源、会话行 | 筛选来源、查看最近一轮问答、复制回复 |
| 详情中的斜箭头 | 尝试用 `codex://threads/…` 打开 Codex 桌面会话 |
| 详情中的终端按钮 | 复制 `codex resume <id>` 或 `claude --resume <id>`，在原项目目录手动运行 |
| 共享屏幕前开启隐私模式 | 隐藏项目名、标题、提问、回复和工具名，保留来源与状态 |

黄色表示进行中，绿色表示已完成，橙色表示等待回答，红色表示出错。进行中或等待状态超过 15 分钟没有日志更新时，标记为「暂无更新」。这并不说明进程已经退出。

## 数据来源与边界

- **Codex** 读取 `~/.codex/sessions/**/*.jsonl` 和标题索引 `~/.codex/session_index.jsonl`。根据 `task_complete` 或 `turn_completed` 判断一轮回答已结束，优先用 `turn_id` 去重。无需注册 `Stop` Hook，保留现有配置。额度来自最近一次有效的 `rate_limits` 快照，百分比表示**已用**。重置后隐藏过期窗口，多窗口可在设置中查看。切换账号后，以后续写入的快照为准。
- **Claude Code** 读取 `~/.claude/projects/*/*.jsonl`，解析提问、文本、工具调用与结束原因。普通 Claude 网页聊天及没有写入上述目录的桌面聊天不在监听范围内。不会推测 Claude 订阅额度。
- **只读监听** 取决于客户端写入日志的时间和格式。工具询问、失败和完成以可识别的事件为准，启动时不会重播历史提醒。一批更新里有多个完成事件时只展示一张卡片，未写入日志的事件无法触发提醒。请在原客户端回答或审批。Codex 深链处理依赖桌面版本，跳转不可用时可复制恢复命令。
- **记录范围** 以文件修改时间为准，近七天同一 ID 合并显示。新发现的大文件先读最后 2 MiB，必要时在最后 32 MiB 中寻找提问。超过 2 MiB 的单行会跳过，超长会话可能只显示部分内容。提问最多显示 8,000 字符，回复最多 24,000 字符。完整记录请回原工具查看。

## 隐私与排障

应用没有联网服务、遥测或云端存储，不读取 API 密钥，不修改 Agent 配置。日志在内存解析，系统偏好仅保存声音和隐私选项。悬停检测通过移动和拖动事件以及当前位置判断指针是否在岛内，不记录轨迹。手动复制会将内容写入系统剪贴板。隐私模式仅改变界面，分享屏幕前请先开启。

- **没有会话**　检查设置里的目录状态、是否已有最近使用记录。使用自定义目录时，从有 `CODEX_HOME` 或 `CLAUDE_CONFIG_DIR` 环境变量的终端启动可执行文件，变量应为绝对路径。Finder 不继承 shell 的环境变量。
- **完成提醒延迟**　Codex 可能长时间保持日志文件打开。微光岛会检查已发现文件的长度变化，无需重启 Codex 或安装 Hook。完成事件写入后，收起状态显示 5 秒预览，面板已展开时留意左上角。检查版本是否为 v1.1.2 或更新版本。
- **无法展开**　把指针移出再移回主屏幕顶端中央，停留片刻。自 v1.1.4 起，鼠标按键处于按下状态或系统没有送达移动事件时，微光岛也会检查指针位置。还可从菜单栏图标打开。若快捷键被其他应用占用，面板底部会提示。连接外接屏后看系统设置中指定的主屏幕。
- **查看诊断**　先退出应用，再在终端执行 `/Applications/GlintIsland.app/Contents/MacOS/GlintIsland --diagnostics`。诊断只输出提醒来源和状态、会话计数与快捷键注册结果，并静音。反馈请提供版本、复现步骤和脱敏统计，避免上传原始日志。
- **卸载**　在设置中关闭登录启动并退出，把应用移到废纸篓即可。两个 Agent 的原始会话不受影响。

<a id="build"></a>
## 从源码构建

需要 macOS 14+ 和 Xcode 命令行工具。使用 Swift、AppKit、SwiftUI、FSEvents 和 ServiceManagement，无第三方运行依赖。

```sh
git clone https://github.com/weiambt/GlintIsland.git
cd GlintIsland
./scripts/test.sh
./scripts/build.sh
open dist/GlintIsland.app
```

构建脚本编译 `arm64` 和 `x86_64`，用 `lipo` 合并并校验本地签名。运行 `./scripts/package.sh` 生成 `dist/GlintIsland.dmg` 和 `dist/SHA256SUMS`。

## 验证与贡献

| 检查 | 覆盖内容 |
| --- | --- |
| `./scripts/test.sh` | 合成事件、并发、去重、半行与大块追加、截断、过期、错误和恢复命令 |
| `./scripts/test-panel.sh` | 在图形桌面上渲染合成会话，检查悬停、固定、筛选、完成卡片、隐私与静音，输出 `.build/*.png` |
| `./scripts/test-live.sh` | 构建后，在临时目录保持 Codex 写入文件打开，验证两轮提醒和 Claude 状态变化 |
| `./scripts/test.sh local` | 可选，只读本机日志，要求两种来源均有问答且 Codex 有有效额度，只输出统计 |

[架构和测试说明](DEVELOPMENT.md) · [提交问题](https://github.com/weiambt/GlintIsland/issues) · [MIT 许可证](LICENSE)

微光岛是独立项目，交互灵感来自 Vibe Island。与 OpenAI、Anthropic 和 Apple 无隶属关系。
