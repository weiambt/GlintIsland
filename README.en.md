# Glint Island · 微光岛

A free, MIT-licensed macOS menu bar app for following Codex and Claude Code sessions. Move the pointer to the top of your main display to see the most recent prompt, response and status for each session.

[Interactive demo](https://weiambt.github.io/GlintIsland/) · [Download for Mac](https://github.com/weiambt/GlintIsland/releases/latest/download/GlintIsland.dmg) · [简体中文](README.md)

<img src="docs/preview.png" alt="Three visible rows in a scrollable list of synthetic sessions" width="580">

## Install

Requires macOS 14 or later. The universal app includes Apple silicon and Intel binaries. The current interface is in Simplified Chinese.

1. Download **GlintIsland.dmg** and **SHA256SUMS** from [Releases](https://github.com/weiambt/GlintIsland/releases/latest). Run `shasum -a 256 -c SHA256SUMS` in the download folder.
2. Open the disk image and drag the app into Applications. Launch it from Finder. It runs without a Dock icon.
3. This build is ad hoc signed and has no Apple notarization. If macOS blocks it, verify the source and checksum before using **System Settings → Privacy & Security → Open Anyway**. You can also build it locally.

Disable other notch overlays if they occupy the same screen area.

## Use

- Hover over the notch to see a slight lift, then pause for about 210 ms to reveal the panel. Hover also works during a drag or when a pointer movement event is missed. The list shows up to three sessions at once. Scroll to reach the others. Move away for 340 ms to collapse it, or press **Control + Option + G**. The shortcut or a menu bar click pins the panel open. Click the pin to restore automatic collapse.
- A finished turn opens a five-second preview with the session title and up to two lines of text. Hover for details or click to pin. Privacy mode hides both the title and reply. If the panel is already open, its header updates without switching views.
- A yellow sprite means working, green means completed, orange means waiting and red means a failure. A running or waiting session becomes quiet after 15 minutes without updates.
- Click a row to inspect the latest exchange. Copy the reply or a resume command. Run the command yourself in the original project directory. The arrow attempts to open a Codex desktop thread. Handle prompts and approvals in the original agent.
- Right-click the menu bar icon for privacy mode, sound, launch at login and quit. Hide project and message text before sharing your screen.

## Privacy and limitations

The app reads recent JSONL files under `~/.codex/sessions` and `~/.claude/projects` and titles from `~/.codex/session_index.jsonl`. It supports absolute `CODEX_HOME` and `CLAUDE_CONFIG_DIR` overrides in the process environment. There are no account requirements, license checks, hooks, API keys, telemetry or network queries. Text stays in memory unless you copy it to the system clipboard. Your usual agent service charges still apply.

Session status is inferred from events written by each client. For Codex, the app watches `task_complete` and `turn_completed`, using `turn_id` when available to avoid duplicate alerts. It checks known log sizes for appends even when Codex keeps a file open. No Codex restart is required. It leaves existing `Stop` hooks untouched. Startup skips old alerts and simultaneous updates share a single preview. The app covers files modified in the past seven days. It shows Codex quota **used** when an unexpired rate-limit snapshot exists. It does not monitor browser chats, guess Claude subscription limits or accept permissions on your behalf. Long conversations may have incomplete previews. See [implementation limits](DEVELOPMENT.md).

## Build and test

Install the Xcode command line tools, then run these commands on a Mac.

```sh
git clone https://github.com/weiambt/GlintIsland.git
cd GlintIsland
./scripts/test.sh
./scripts/build.sh
./scripts/test-panel.sh
./scripts/test-live.sh
./scripts/package.sh
open dist/GlintIsland.app
```

Panel and live tests require a graphical desktop. Quit any existing instance before running them. Use [Issues](https://github.com/weiambt/GlintIsland/issues) to share reproducible bugs. Please send only synthetic examples and redacted diagnostics.

Inspired by Vibe Island. Independent project, unaffiliated with Apple, OpenAI or Anthropic. [MIT](LICENSE).
