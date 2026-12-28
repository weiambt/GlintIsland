<p align="center">
  <img src="docs/glint.svg" width="68" alt="微光岛的绿色像素小岛">
</p>
<h1 align="center">微光岛 · Glint Island</h1>
<p align="center">在 Mac 屏幕顶部看 Codex 和 Claude Code 的进度。</p>
<p align="center">
  <a href="https://weiambt.github.io/GlintIsland/">官网与交互演示</a> ·
  <a href="https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg">下载 DMG</a> ·
  <a href="https://github.com/weiambt/GlintIsland/releases/latest">更新记录</a> ·
  <a href="#architecture">架构图</a> ·
  <a href="README.en.md">English</a>
</p>
<p align="center">
  <a href="https://github.com/weiambt/GlintIsland/actions/workflows/mac.yml"><img alt="macOS 构建" src="https://github.com/weiambt/GlintIsland/actions/workflows/mac.yml/badge.svg"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-24292f">
  <a href="LICENSE"><img alt="MIT 许可证" src="https://img.shields.io/badge/license-MIT-6bffc1"></a>
</p>

写代码时把长任务交给 Agent，移开鼠标继续工作。微光岛收起时显示活跃会话数，有待答时优先变橙。一轮回答结束时，面板自动展开 5 秒，大小与悬停列表一致，3 条及以上会话时为 580 × 333 点。若你正在浏览其他会话，顶部会提示完成，保留当前页面。

<p align="center"><img width="580" src="docs/preview.png" alt="原生面板的合成示例，首屏显示 3 条会话和 Codex 已用额度，向下滚动查看更多"></p>

**免费开源。** 没有注册、订阅、授权码或会话数量解锁。原有 AI 服务的费用和额度仍由服务商决定。

## 安装

支持 macOS 14 及以上，提供 Apple 芯片与 Intel 通用包。主显示器有无刘海均可使用。

1. 只需下载 [**GlintIsland.dmg**](https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg)。
2. 双击打开 DMG，将 GlintIsland 拖入「应用程序」。
3. 从「应用程序」启动 GlintIsland。它常驻菜单栏，不显示 Dock 图标。若其他灵动岛应用占用同一区域，建议先退出其中一个。

当前版本使用本地临时签名，未经 Apple Developer ID 签名和公证。若 macOS 拦截，仅在确认来源可信后，前往「系统设置 → 隐私与安全性」选择「仍要打开」。也可以[从源码构建](#build)。

<details>
<summary>Releases 里的其他文件有什么用？（可选）</summary>

- `SHA256SUMS` 是安装包的校验清单。若要检查下载是否完整，从[同一版本](https://github.com/weiambt/GlintIsland/releases/latest)下载它，放到 DMG 旁，在该目录运行 `shasum -a 256 -c SHA256SUMS`。输出 `GlintIsland.dmg: OK` 表示文件与清单一致。校验无法替代开发者签名。
- `Source code (zip)` 和 `Source code (tar.gz)` 是 GitHub 为同一版本自动生成的两种源码压缩包，适合阅读或自行编译。任选一种即可。

</details>

首次启动读取最近七天的本地会话。无需填入 API 密钥或授权辅助功能。点击右上角齿轮可以查看两个来源的读取状态、设置提醒声音和登录时启动。

### 启用 Codex 完成提醒

从 `/Applications` 或 `~/Applications` 首次启动时，如果已存在 Codex 目录，应用会运行内置的 [codex-hook.sh](scripts/codex-hook.sh)，在 `~/.codex/hooks.json` 的 `Stop` 末尾注册微光岛。已有配置先备份到同目录的 `hooks.json.glint-*.bak`，保留其他命令和顺序。重复注册不会新增副本。在磁盘映像中试用、运行诊断或从构建目录启动均不会自动注册。

**注册后请亲自审核一次。** 在终端启动 `codex`，输入 [`/hooks`](https://developers.openai.com/codex/hooks/#review-and-trust-hooks)，找到指向已安装应用的 `GlintIsland`、参数为 `--codex-stop` 的命令，确认后选择信任。微光岛设置中的「已注册」只说明命令已写入。重启不能代替信任。未信任、停用或客户端不支持 Hook 时，日志监听仍然可用。

右键菜单栏图标，在「Codex Stop」一行可注册或移除。若先安装微光岛、后安装 Codex，请在此注册。移动应用后请移除再注册并重新审核。若配置文件损坏或是符号链接，脚本会拒绝写入。终端操作请按实际安装路径选择对应命令。

- 注册用 `/Applications/GlintIsland.app/Contents/Resources/codex-hook.sh install`
- 移除用 `/Applications/GlintIsland.app/Contents/Resources/codex-hook.sh remove`

## 操作

| 操作 | 效果 |
| --- | --- |
| 鼠标移入 / 移出主屏幕顶部 | 先轻微放大，停留约 0.21 秒弹出列表，首屏最多 3 条，滚动查看更多。离开约 0.34 秒自动收起 |
| 移入完成弹窗 | 保持展开，滚动阅读本轮问答。v1.2.0 先显示预览，`main` 分支直接显示详情。静音时仍会弹出，隐私模式下隐藏对话内容 |
| `⌃ Control` + `⌥ Option` + `G` 或点击菜单栏图标 | 固定展开 / 收起 |
| 点击图钉 | 切换固定状态 |
| 右键菜单栏图标 | 打开设置 |
| 点击来源、会话行 | 筛选来源、查看最近一轮问答、复制回复 |
| 详情中的斜箭头 | 尝试用 `codex://threads/…` 打开 Codex 桌面会话 |
| 详情中的终端按钮 | 复制 `codex resume <id>` 或 `claude --resume <id>`，在原项目目录手动运行 |
| 共享屏幕前开启隐私模式 | 隐藏项目名、标题、提问、回复和工具名，保留来源与状态 |

黄色表示进行中，绿色表示已完成，橙色表示等待回答，红色表示出错。进行中或等待状态超过 15 分钟没有日志更新时，标记为「暂无更新」。这并不说明进程已经退出。

<a id="architecture"></a>
## 架构与核心思路

Glint Island 在本机读取会话日志。**日志提供问答内容，Codex Stop Hook 可以提前通知应用一轮回答已结束。** 两条路径都经过同一个会话缓存，最后由界面决定如何提醒。

```mermaid
flowchart TD
    logs["Codex / Claude Code 日志变化"] --> watch["Watcher · 串行调度扫描"]
    timer["定时检查文件变化"] --> watch
    stop["Codex Stop Hook（可选）"] -->|会话 ID 和轮次 ID| watch
    watch --> monitor["Monitor · 增量读取并缓存"]
    monitor --> session["Session · 解析提问、回复和状态"]
    session --> snapshot["Snapshot · 对比前后两次会话快照"]
    snapshot --> app["Application · 选择提醒并控制窗口"]
    app --> island["Island · 显示列表、问答详情或顶部提示"]
```

1. **发现更新。** [Watcher](Sources/Watcher.swift) 合并短时间内的文件变化，并定时检查文件大小，补上客户端持续写入但尚未关闭文件时的更新。[Monitor](Sources/Monitor.swift) 记录读取位置，[Session](Sources/Session.swift) 将两种客户端的日志解析为统一的会话状态。
2. **同一轮只提醒一次。** 例如 [Stop 回调](Sources/CodexHook.swift) 先到，应用只接受与日志中活跃轮次匹配的 `session_id` 和 `turn_id`，记录完成并提醒。随后日志写入同一轮的最终回复时，界面只补齐正文。若日志先记录完成，迟到的回调会被忽略。未启用 Hook 时，日志也能独立触发提醒。
3. **保留正在看的内容。** [Application](Sources/Application.swift) 首次扫描只建立基线。后续每批更新最多选一条提醒。当前 `main` 分支在收起时直接打开[问答详情](Sources/Island.swift)，鼠标移入可继续阅读，手动浏览时只更新顶部提示。

**后续设计方向**是把两种客户端的解析器分开，按轮次统一处理完成事件，并用独立的界面状态机管理悬停、固定和自动收起。上图展示当前实现。

## 数据来源与边界

- **Codex** 读取 `~/.codex/sessions/**/*.jsonl` 和标题索引 `~/.codex/session_index.jsonl`。收到 `Stop` 后按 `session_id` 和 `turn_id` 匹配本机正在进行的轮次。日志中的 `task_complete` 或 `turn_completed` 也能触发完成提醒。同一会话、同一轮只提醒一次。额度来自最近一次有效的 `rate_limits` 快照，百分比表示**已用**。重置后隐藏过期窗口，多窗口可在设置中查看。切换账号后，以后续写入的快照为准。
- **Claude Code** 读取 `~/.claude/projects/*/*.jsonl`，解析提问、文本、工具调用与结束原因。普通 Claude 网页聊天及没有写入上述目录的桌面聊天不在监听范围内。不会推测 Claude 订阅额度。
- **状态判断** 取决于客户端写入日志的时间和格式。工具询问、失败和完成以可识别的事件为准，启动时不会重播历史提醒。一批更新里有多个完成事件时只展示一张卡片，缺少可匹配的会话记录时可能无法提醒。请在原客户端回答或审批。Codex 深链处理依赖桌面版本，跳转不可用时可复制恢复命令。
- **记录范围** 以文件修改时间为准，近七天同一 ID 合并显示。新发现的大文件先读最后 2 MiB，必要时在最后 32 MiB 中寻找提问。超过 2 MiB 的单行会跳过，超长会话可能只显示部分内容。提问最多显示 8,000 字符，回复最多 24,000 字符。完整记录请回原工具查看。

## 隐私与排障

应用没有联网服务、遥测或云端存储，不读取 API 密钥。注册与移除只更新 Codex 的 hooks.json 并备份原文件，不改信任设置。Hook 通过本机分布式通知传递会话和轮次 ID，同一用户下的进程可监听这两个 ID。通知不含提问、回复或工作目录。会话日志在内存解析，系统偏好保存声音、隐私选项和首次注册标记。悬停检测通过移动和拖动事件以及当前位置判断指针是否在岛内，不记录轨迹。手动复制会将内容写入系统剪贴板。隐私模式仅改变界面，分享屏幕前请先开启。

- **没有会话**　检查设置里的目录状态、是否已有最近使用记录。使用自定义目录时，从有 `CODEX_HOME` 或 `CLAUDE_CONFIG_DIR` 环境变量的终端启动可执行文件，变量应为绝对路径。Finder 不继承 shell 的环境变量。
- **完成提醒延迟**　先检查微光岛设置中的注册状态，再用 Codex 的 `/hooks` 核对是否已信任并启用。若当前客户端尚未加载新配置，可在保存工作后重新打开 Codex。日志监听无需重启。面板已展开时，完成提示显示在左上角。
- **无法展开**　把指针移出再移回主屏幕顶端中央，停留片刻。自 v1.1.4 起，鼠标按键处于按下状态或系统没有送达移动事件时，微光岛也会检查指针位置。还可从菜单栏图标打开。若快捷键被其他应用占用，面板底部会提示。连接外接屏后看系统设置中指定的主屏幕。
- **查看诊断**　先退出应用，再在终端执行 `/Applications/GlintIsland.app/Contents/MacOS/GlintIsland --diagnostics`。诊断只输出提醒来源和状态、会话计数与快捷键注册结果，并静音。反馈请提供版本、复现步骤和脱敏统计，避免上传原始日志。
- **卸载**　先在微光岛设置中移除 Codex Stop，关闭登录启动，再退出并删除应用。若已删除应用，可在 hooks.json 中仅移除带有 `# io.github.weiambt.GlintIsland` 标记的命令。两个 Agent 的原始会话不受影响。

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

## 自动化与官网

[GitHub Actions](https://github.com/weiambt/GlintIsland/actions) 记录两类任务的执行结果和日志。

- [macOS](.github/workflows/mac.yml) 在源码、测试、资源或脚本等变更推送到 `main` 时运行，也支持拉取请求和手动触发。它测试会话解析、编译双架构应用，并在临时目录验证 Hook 注册和移除。
- `pages-build-deployment` 由 GitHub Pages 管理，从 `main` 分支的 [docs/](docs/) 发布[官网](https://weiambt.github.io/GlintIsland/)。入口是 [index.html](docs/index.html)，样式在 [site.css](docs/site.css)，交互演示在 [demo.js](docs/demo.js)。

网站部署和应用发版相互独立。下载按钮始终指向 [Releases](https://github.com/weiambt/GlintIsland/releases/latest) 中的最新发行版，推送源码不会替换 DMG。

## 验证与贡献

| 检查 | 覆盖内容 |
| --- | --- |
| `./scripts/test.sh` | 合成事件、并发、去重、半行与大块追加、截断、过期、错误和恢复命令 |
| `./scripts/test-panel.sh` | 在图形桌面上渲染合成会话，检查悬停、固定、筛选、完成卡片、隐私与静音，输出 `.build/*.png` |
| `python3 scripts/test-hook.py` | 构建后，在隔离目录测试注册、重复安装、备份、移除和损坏配置保护 |
| `./scripts/test-live.sh` | 在临时目录执行注册的命令，验证 Hook 与日志不同到达顺序、去重和 Claude 状态变化 |
| `./scripts/test.sh local` | 可选，只读本机日志，要求两种来源均有问答且 Codex 有有效额度，只输出统计 |

[架构和测试说明](DEVELOPMENT.md) · [提交问题](https://github.com/weiambt/GlintIsland/issues) · [MIT 许可证](LICENSE)

微光岛是独立项目，交互灵感来自 Vibe Island。与 OpenAI、Anthropic 和 Apple 无隶属关系。
