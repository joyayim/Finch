<div align="center">

<h1>Finch for Mac</h1>

<p><strong>A workspace at the top of your Mac screen.</strong><br />Check what's playing, join your next meeting, drop a file, or respond to a local AI agent without leaving what you're doing.</p>

<p>
  <kbd><strong>English</strong></kbd>
  <a href="docs/languages/README.zh-CN.md"><kbd>简体中文</kbd></a>
  <a href="docs/languages/README.ja.md"><kbd>日本語</kbd></a>
  <a href="docs/languages/README.ko.md"><kbd>한국어</kbd></a>
</p>

<p><img src="docs/assets/readme/hero-en.png" alt="Finch for Mac: music, calendar, file tray, and local AI agents in one workspace" width="960" /></p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat&amp;label=Release" alt="Latest GitHub release" /></a>
  <a href="docs/INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 and later; compatibility build for macOS 14, 15, and 26" /></a>
  <a href="docs/INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple silicon" /></a>
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

<p>
  <a href="https://x.com/imjoyayim"><img src="docs/assets/badges/follow-x-en.svg" alt="Follow @imjoyayim on X" /></a>
  <a href="https://xhslink.com/o/7MCxjIFIQDg"><img src="docs/assets/badges/follow-xiaohongshu-en.svg" alt="Follow @Joya乔亚言 on Xiaohongshu" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/badge/dynamic/xml?url=https%3A%2F%2Fimg.shields.io%2Fgithub%2Fcommit-activity%2Fm%2Fjoyayim%2FFinch&amp;query=substring-before%28substring-after%28%2F%2A%5Blocal-name%28%29%3D%22svg%22%5D%2F%40aria-label%2C%20%22%3A%20%22%29%2C%20%22%2F%22%29&amp;label=Monthly%20commits&amp;color=1a7f37&amp;style=flat" alt="Commit activity for the past month" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapi.github.com%2Frepos%2Fjoyayim%2FFinch%2Fcommits%2Fmain&amp;query=%24.commit.committer.date&amp;label=Last%20commit&amp;color=0969da&amp;style=flat" alt="Latest commit" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=Closed%20issues&amp;color=57606a&amp;style=flat" alt="Closed issues" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=Downloads&amp;color=8250df&amp;style=flat" alt="Total release downloads" /></a>
</p>

</div>

## Explore the workspaces

[Workspace](#workspace) · [Lyrics](#lyrics) · [Calendar](#calendar) · [Tray](#tray) · [AI Agents](#ai-agents) · [Widgets](#widgets) · [Prompter](#prompter) · [Mirror](#mirror)

### Workspace

Start a focus timer, adjust volume, and check CPU and memory usage.

[![Finch workspace with a focus timer, volume controls, and system stats](docs/assets/features/workspace.webp)](docs/assets/features/workspace.webp)

### Search & Launch

Press `⇧⌘Space` anywhere, choose **Search & Launch** from the menu bar, or click the magnifying glass in the island dock. Search installed apps, files, folders, and Finch commands. Use `↑` / `↓` to select, `Return` to open, and `Esc` to close. Local search uses the macOS Spotlight index for files and does not require an account or subscription.

In the **AI** tab, try “Open the Finch workspace” or “Open Safari.” Finch finds the destination on this Mac and shows a preview. Press `Return` again or click **Confirm open** to proceed, or press `Esc` to cancel. Finch opens its own features directly; apps, files, and explicit web links open through macOS. These requests do not need an API key.

In **All** or **AI**, enter “What’s in my Downloads folder?” and press `Return` to see the item count and recent files and folders. You can also ask about Desktop, Documents, or an exact folder path. Choose an item to review before opening it or showing it in Finder. The list is read on this Mac and stays in the current search session; no file names or contents go to the AI provider for these requests.

Ask “What song am I listening to?” in **All** or **AI** to see the current track, artist, and playback state from Spotify or Apple Music on this Mac. Finch reads metadata from the desktop player using its existing Automation permission. This search does not listen to audio or send your track to the AI provider.

For AI answers, go to **Settings → General → Search & Launch AI** and enter an OpenAI-compatible API URL and your own API key. Click the refresh icon next to **Model**, choose a chat model from the provider’s list, and save. Finch keeps the key in macOS Keychain. Use the **AI** tab to ask a question, or enable automatic answers for text with no local match in **All**. Automatic answers are off by default and skip input that looks like a file path, filename, or address. AI requests send the question to the configured provider; they do not attach files or local results. Your provider may charge for requests.

To replace a saved key, type the new one into the masked **API Key** field and save. The selected model stays in place when the API URL is unchanged. If the Apple Passwords app is installed, the button next to the field opens it so you can retrieve a key you keep there.

The **AI** tab keeps the 30 most recent completed questions and answers on this Mac, including answers from **All**. Select a question to reopen its saved reply without making another request, or choose **Clear history** to remove the records.

### Lyrics

Follow synced lyrics and control playback in Spotify or Apple Music.

[![Synced lyrics and music playback controls](docs/assets/features/lyrics.webp)](docs/assets/features/lyrics.webp)

### Calendar

Browse your schedule and join a meeting in one click.

[![Monthly calendar, events, and a meeting link](docs/assets/features/calendar.webp)](docs/assets/features/calendar.webp)

### Tray

Drop files, convert formats, share over AirDrop, and find items in your clipboard history.

[![File tray, Markdown to PDF conversion, and AirDrop](docs/assets/features/tray.webp)](docs/assets/features/tray.webp)

### AI Agents

Watch local agent activity and approve or deny requests from connected tools.

In **Agent Workbench → Traces**, select a captured step to diagnose it with a model, review or correct the score, and export feedback as JSON. [Agent Workbench setup](docs/AGENT_OBSERVABILITY.md) explains how to capture step content and configure a judge.

[![Codex command approval in the AI Agents workspace](docs/assets/features/agents.webp)](docs/assets/features/agents.webp)

### Widgets

Check off tasks, jot down a note, or run a macOS shortcut.

[![To-dos, notes, and macOS Shortcuts](docs/assets/features/widgets.webp)](docs/assets/features/widgets.webp)

### Prompter

Import a script and scroll automatically after a countdown, or have the text follow your voice.

[![Prompter script, scrolling modes, and speed controls](docs/assets/features/prompter.webp)](docs/assets/features/prompter.webp)

### Mirror

Check your camera before a meeting and adjust the screen's fill light.

[![Mirrored camera preview and a warm fill light](docs/assets/features/mirror.webp)](docs/assets/features/mirror.webp)

---

**Next steps** · [Install](#download-and-install) · [Get started](#get-started) · [AI agent bridge](#connect-local-ai-agents) · [Privacy](#permissions-and-privacy) · [Build](#build-from-source) · [Docs](#docs-and-contributing)

## Download and install

Open ** → About This Mac** to check your macOS version and chip. Finch **1.0.1 (Build 2)** offers two DMGs for **Apple silicon (arm64)**. Choose the one for your Mac.

| Your Mac | Download |
| --- | --- |
| **macOS 27 or later** | [Main build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg). Requires macOS 27.0 and detects native touch on supported hardware. Packaging and signature checks passed; launch on macOS 27 hardware has yet to be verified. |
| **macOS 26 Tahoe, 15 Sequoia, or 14 Sonoma** | [Compatibility build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg). Requires macOS 14.0 and uses a mouse or trackpad. Launch was verified on macOS 26.6.2; macOS 14 and 15 have yet to be tested on hardware. |
| **Intel Mac or macOS 13 and earlier** | No installer is available for this release. |

Open the DMG, drag `Finch.app` into **Applications**, then open it from there. See the [installation guide](docs/INSTALL.md) for first launch and troubleshooting. For other versions, browse [all releases](https://github.com/joyayim/Finch/releases).

> [!TIP]
> If macOS says this version of Finch isn't compatible, check the table above and download the matching build. Both DMGs contain apps that are ad hoc signed and haven't been notarized by Apple. If macOS can't verify the developer, confirm that the DMG came from the official release and check its [SHA-256 checksum](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt).

## Get started

Finch is a native Mac app built with SwiftUI and AppKit. Hover by the notch to check your focus timer, see when your next meeting starts, or find out whether Codex needs approval. Click to open the workspace and press `Esc` to close it. No account is required, and core data stays on your Mac.

Finch appears on either side of the notch. On a screen without a notch, turn on the virtual island in **Finch Settings → General**.

| To… | Do this |
| --- | --- |
| **Glance at activity** | Hover over either side to preview music, meetings, the file tray, a timer, or AI agent activity. The sides also show live activity such as playback, an upcoming meeting, or a pending approval. |
| **Open a workspace** | Click either side or a preview card. You can also choose **Toggle Dynamic Island** from the Finch menu bar icon, or swipe down on the island if gestures are enabled. |
| **Switch workspaces or close** | Use the bottom navigation or swipe left or right. With the workspace focused, press `Esc` to close it. You can also click outside or swipe up. |
| **Drop a file** | Drag a file from Finder to the top of the screen, or shake the pointer while dragging to bring up the tray, then drop it in the target. You can change this behavior in **Drop Zone** settings. |

In **Finch Settings**, choose an island style and material, then adjust hover, gestures, and navigation. The interface supports English, Simplified Chinese, Traditional Chinese, and Japanese, and can follow your system language.

## Connect local AI agents

Finch listens on `http://127.0.0.1:27182` by default. Connect OpenAI Codex, Claude Code, or a terminal script by calling [`finch-hook.sh`](Scripts/finch-hook.sh) or sending events to the bridge. The island can show activity and usage, and open an approval card for requests that need a decision.

```mermaid
flowchart LR
    CLI["Local AI agent or script"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch bridge"]
    Bridge -->|"Activity and usage"| Island["Island and AI Agents workspace"]
    Bridge -->|"Wait for approval (wait: true)"| Card["Approval card: approve or deny"]
    Card -->|"JSON decision"| CLI
```

```bash
# Check bridge health
./Scripts/finch-hook.sh health

# Report session activity
./Scripts/finch-hook.sh event "Codex" "main" "running_tool" "Running swift test..." 32000

# Wait for an approval decision in Finch
./Scripts/finch-hook.sh approve "Codex" "Bash" "swift test" "$PWD"

# Report usage with example values
./Scripts/finch-hook.sh usage "Codex" 0.35 0.22 "2h until reset"
```

If **Finch Settings → AI Agents** shows the fallback port `27183`, run the script with `FINCH_PORT=27183`. `approve` returns the decision to the caller, which decides whether to proceed.

## Permissions and privacy

Finch requires no account and sends no telemetry. Core data is stored in `~/Library/Application Support/Finch/`, and cached lyrics are in `~/Library/Caches/Finch/Lyrics/`. Finch queries Apple iTunes for music metadata and cover art, and LRCLIB for lyrics. Those lookups require an internet connection.

When you confirm a step diagnosis, Finch sends the captured step content to the model endpoint you configured. The API key you enter is stored in Keychain.

| macOS permission | What Finch uses it for | When it is used |
| --- | --- | --- |
| **Calendar and Reminders** | Read your schedule, add events, and import incomplete tasks. | When you grant access from Calendar or Widgets. |
| **Automation (Apple Events)** | Read the current track and control playback or volume in Spotify or Apple Music. | When you check what's playing in the launcher or use Lyrics or the volume control. |
| **Camera** | Show a live, mirrored preview. | While Mirror is open. The camera stops when you leave Mirror or close the workspace. |
| **Microphone** | Measure microphone levels locally for the prompter's Voice Follow mode. | Only while Voice Follow is enabled. Audio is never recorded or saved. |

## Build from source

Use an **Apple silicon Mac**, **Swift 6.4**, and **Xcode with the macOS 27 SDK**. Both deployment targets use the same toolchain.

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# Test with the macOS 14 compatibility target
FINCH_DEPLOYMENT=macos14 swift test

# Build the macOS 27 main app
./Scripts/build_app.sh

# For macOS 26, 15, or 14, use: FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh
open build/Finch.app
```

<details>
<summary><strong>Package, sign, and notarize a release</strong></summary>

```bash
# Package the macOS 27 main build
./Scripts/package_release_dmg.sh

# Package the macOS 14+ compatibility build
FINCH_DEPLOYMENT=macos14 ./Scripts/package_release_dmg.sh

# Sign with Developer ID and Hardened Runtime, then submit for notarization
APP_VERSION="1.0.1" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

See the [entitlements](Packaging/Finch.entitlements), [original logo](finch-logo.jpeg), [macOS app icon](Packaging/AppIcon.icns), [build script](Scripts/build_app.sh), and [packaging script](Scripts/package_release_dmg.sh).

</details>

## FAQ

- **Finch says it isn't compatible with my macOS version.** Check your Mac's version and chip in **About This Mac** and choose the matching build in the [download table](#download-and-install).
- **My meetings don't show up.** Open Finch's **Calendar** workspace and grant Calendar access, or check **System Settings → Privacy & Security → Calendars**.
- **Lyrics don't follow the song that's playing.** Play a track in the Spotify or Apple Music desktop app and allow Automation access if macOS asks.
- **The island doesn't line up with my screen.** Open **Finch Settings** from the menu bar icon or by right-clicking the island. Adjust the top inset, notch clearance width, and hover delay.

## Docs and contributing

- [Report a bug](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml) or [request a feature](https://github.com/joyayim/Finch/issues/new?template=feature_request.yml).
- [Installation and first launch](docs/INSTALL.md) covers build selection, checksums, and permissions.
- The [changelog](CHANGELOG.md) records what shipped; the [roadmap](docs/ROADMAP.md) lists ideas under consideration.
- The [contributing guide](CONTRIBUTING.md) explains how to build, test, and submit changes.
- See the [code of conduct](CODE_OF_CONDUCT.md) and the [accessibility statement](ACCESSIBILITY.md). Follow the [security policy](SECURITY.md) to report a vulnerability privately.

[MIT + NO CLAUDE](LICENSE) is a custom MIT-based license. It prohibits using covered Finch code or documentation with Anthropic’s Claude models. [MIT permissions](docs/licenses/legacy-mit.txt) granted for earlier versions remain in effect.
