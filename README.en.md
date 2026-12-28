# Glint Island · 微光岛

A free, MIT-licensed macOS menu bar app for following Codex and Claude Code sessions. Move the pointer to the top of your main display to see the most recent prompt, response and status for each session.

[Interactive demo](https://weiambt.github.io/GlintIsland/) · [Download for Mac](https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg) · [简体中文](README.md)

<img src="docs/preview.png" alt="Three visible rows in a scrollable list of synthetic sessions" width="580">

## Install

Requires macOS 14 or later. The universal app includes Apple silicon and Intel binaries. The current interface is in Simplified Chinese.

1. Download [**GlintIsland.dmg**](https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg). This is the only file you need.
2. Open the disk image and drag GlintIsland into Applications.
3. Launch GlintIsland from Applications. It runs in the menu bar without a Dock icon.

This build is ad hoc signed and has no Apple notarization. If macOS blocks it, use **System Settings → Privacy & Security → Open Anyway** only if you trust the source. You can also [build it locally](#build-and-test).

<details>
<summary>What are the other release files for? (Optional)</summary>

- To check the download, put `SHA256SUMS` from the [same release](https://github.com/weiambt/GlintIsland/releases/latest) next to the DMG and run `shasum -a 256 -c SHA256SUMS` in that folder. `GlintIsland.dmg: OK` means the file matches the checksum. This check cannot establish the developer's identity.
- GitHub provides the source for the same tag in two formats, `Source code (zip)` and `Source code (tar.gz)`. Choose either to read or build the code.

</details>

Disable other notch overlays if they occupy the same screen area.

### Codex Stop hook

On first launch from `/Applications` or `~/Applications` with an existing Codex home, the bundled [installer](scripts/codex-hook.sh) appends one Stop handler to `~/.codex/hooks.json`. It backs up existing settings as `hooks.json.glint-*.bak`, preserves other handlers and skips duplicate registrations. Running from the disk image, build directory or in diagnostic mode skips automatic setup.

**Review the command before enabling it.** Open Codex CLI, enter [`/hooks`](https://developers.openai.com/codex/hooks/#review-and-trust-hooks) and review the installed GlintIsland executable with the `--codex-stop` argument. Codex skips untrusted commands. Restarting alone cannot grant trust. Log monitoring continues independently.

Right-click the menu bar icon to register (注册) or remove (移除) this handler. Remove it before uninstalling or moving the app. If needed, run `/Applications/GlintIsland.app/Contents/Resources/codex-hook.sh remove` or replace `remove` with `install` to register. Adjust the path for a user-only installation. The installer refuses malformed files and symbolic links.

## Use

- Hover over the notch to see a slight lift, then pause for about 210 ms to reveal the panel. Hover also works during a drag or when a pointer movement event is missed. The list shows up to three sessions at once. Scroll to reach the others. Move away for 340 ms to collapse it, or press **Control + Option + G**. The shortcut or a menu bar click pins the panel open. Click the pin to restore automatic collapse.
- A finished turn opens the panel for five seconds at the same size as the hover list, up to 580 × 333 points. Version 1.2.0 starts with a preview. The `main` branch opens the exchange directly. Move the pointer inside to keep reading. Privacy mode hides the title and messages. If you are already browsing, the header updates without switching views.
- A yellow sprite means working, green means completed, orange means waiting and red means a failure. A running or waiting session becomes quiet after 15 minutes without updates.
- Click a row to inspect the latest exchange. Copy the reply or a resume command. Run the command yourself in the original project directory. The arrow attempts to open a Codex desktop thread. Handle prompts and approvals in the original agent.
- Right-click the menu bar icon for privacy mode, sound, launch at login and quit. Hide project and message text before sharing your screen.

## Architecture

Local logs supply the conversation text. An optional Codex Stop hook can signal completion before the final log entry arrives. Both paths share the same session cache.

```mermaid
flowchart TD
    logs["Codex / Claude Code log changes"] --> watch["Watcher · serialize scans"]
    timer["Periodic file checks"] --> watch
    stop["Optional Codex Stop hook"] -->|Session and turn IDs| watch
    watch --> monitor["Monitor · read new bytes and cache state"]
    monitor --> session["Session · parse prompts, replies and status"]
    session --> snapshot["Snapshot · compare with the previous scan"]
    snapshot --> app["Application · choose an alert and control the window"]
    app --> island["Island · show the list, exchange or header update"]
```

1. [Watcher](Sources/Watcher.swift) coalesces file events and checks for new bytes while a client keeps its log open. [Monitor](Sources/Monitor.swift) tracks read offsets. [Session](Sources/Session.swift) maps both log formats to a shared session model.
2. If [Stop](Sources/CodexHook.swift) arrives first, the app checks `session_id` and `turn_id` against an active turn and records its completion. The final log entry fills in the reply without another alert. If the log records completion first, the app ignores the late hook.
3. [Application](Sources/Application.swift) uses the first scan as a baseline and chooses at most one alert per subsequent batch. On `main`, [Island](Sources/Island.swift) shows the completed exchange directly when collapsed and preserves the user's view while browsing.

Future work includes separate client parsers, unified per-turn events and a state machine for hover, pinning and automatic dismissal. The diagram describes the current implementation.

## Privacy and limitations

The app reads recent JSONL files under `~/.codex/sessions` and `~/.claude/projects` and titles from `~/.codex/session_index.jsonl`. It supports absolute `CODEX_HOME` and `CLAUDE_CONFIG_DIR` overrides in the process environment. There are no account requirements, license checks, API keys, telemetry or network queries. The Stop command sends only session and turn IDs through a local distributed notification, observable by other local apps in the same login session. Text stays in memory unless you copy it to the system clipboard. Your usual agent service charges still apply.

Session status is inferred from events written by each client. Codex Stop matches an active session and turn in the transcript. The app also watches `task_complete` and `turn_completed`, deduplicating alerts by session and turn ID. It checks known log sizes for appends even when Codex keeps a file open. Log monitoring requires no Codex restart. Reload Codex if it has not picked up new hook settings. Startup skips old alerts and simultaneous updates share a single preview. The app covers files modified in the past seven days. It shows Codex quota **used** when an unexpired rate-limit snapshot exists. It does not monitor browser chats, guess Claude subscription limits or accept permissions on your behalf. Long conversations may have incomplete previews. See [implementation limits](DEVELOPMENT.md).

## Automation and website

[GitHub Actions](https://github.com/weiambt/GlintIsland/actions) records automated runs. The [macOS workflow](.github/workflows/mac.yml) tests parsing, builds both architectures and checks hook registration and removal. GitHub Pages runs `pages-build-deployment` to publish the [website](https://weiambt.github.io/GlintIsland/) from [docs/](docs/) on `main`, starting with [index.html](docs/index.html). The download button points to the latest GitHub Release. Neither workflow publishes a new DMG.

## Build and test

Install the Xcode command line tools, then run these commands on a Mac.

```sh
git clone https://github.com/weiambt/GlintIsland.git
cd GlintIsland
./scripts/test.sh
./scripts/build.sh
python3 scripts/test-hook.py
./scripts/test-panel.sh
./scripts/test-live.sh
./scripts/package.sh
open dist/GlintIsland.app
```

Panel and live tests require a graphical desktop. Quit any existing instance before running them. Use [Issues](https://github.com/weiambt/GlintIsland/issues) to share reproducible bugs. Please send only synthetic examples and redacted diagnostics.

Inspired by Vibe Island. Independent project, unaffiliated with Apple, OpenAI or Anthropic. [MIT](LICENSE).
