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

### Codex Stop hook

On first launch from `/Applications` or `~/Applications` with an existing Codex home, the bundled [installer](scripts/codex-hook.sh) appends one Stop handler to `~/.codex/hooks.json`. It backs up existing settings as `hooks.json.glint-*.bak`, preserves other handlers and skips duplicate registrations. Running from the disk image, build directory or in diagnostic mode skips automatic setup.

**Review the command before enabling it.** Open Codex CLI, enter [`/hooks`](https://developers.openai.com/codex/hooks/#review-and-trust-hooks) and review the installed GlintIsland executable with the `--codex-stop` argument. Codex skips untrusted commands. Restarting alone cannot grant trust. Log monitoring continues independently.

Right-click the menu bar icon to register (注册) or remove (移除) this handler. Remove it before uninstalling or moving the app. If needed, run `/Applications/GlintIsland.app/Contents/Resources/codex-hook.sh remove` or replace `remove` with `install` to register. Adjust the path for a user-only installation. The installer refuses malformed files and symbolic links.

## Use

- Hover over the notch to see a slight lift, then pause for about 210 ms to reveal the panel. Hover also works during a drag or when a pointer movement event is missed. The list shows up to three sessions at once. Scroll to reach the others. Move away for 340 ms to collapse it, or press **Control + Option + G**. The shortcut or a menu bar click pins the panel open. Click the pin to restore automatic collapse.
- A finished turn opens a five-second preview the same size as the hover list, up to 580 × 333 points. Hover for a scrollable view at the same size or click to pin. Privacy mode hides both the title and reply. If the panel is already open, its header updates without switching views.
- A yellow sprite means working, green means completed, orange means waiting and red means a failure. A running or waiting session becomes quiet after 15 minutes without updates.
- Click a row to inspect the latest exchange. Copy the reply or a resume command. Run the command yourself in the original project directory. The arrow attempts to open a Codex desktop thread. Handle prompts and approvals in the original agent.
- Right-click the menu bar icon for privacy mode, sound, launch at login and quit. Hide project and message text before sharing your screen.

## Privacy and limitations

The app reads recent JSONL files under `~/.codex/sessions` and `~/.claude/projects` and titles from `~/.codex/session_index.jsonl`. It supports absolute `CODEX_HOME` and `CLAUDE_CONFIG_DIR` overrides in the process environment. There are no account requirements, license checks, API keys, telemetry or network queries. The Stop command sends only session and turn IDs through a local distributed notification, observable by other local apps in the same login session. Text stays in memory unless you copy it to the system clipboard. Your usual agent service charges still apply.

Session status is inferred from events written by each client. Codex Stop matches an active session and turn in the transcript. The app also watches `task_complete` and `turn_completed`, deduplicating alerts by session and turn ID. It checks known log sizes for appends even when Codex keeps a file open. Log monitoring requires no Codex restart. Reload Codex if it has not picked up new hook settings. Startup skips old alerts and simultaneous updates share a single preview. The app covers files modified in the past seven days. It shows Codex quota **used** when an unexpired rate-limit snapshot exists. It does not monitor browser chats, guess Claude subscription limits or accept permissions on your behalf. Long conversations may have incomplete previews. See [implementation limits](DEVELOPMENT.md).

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
