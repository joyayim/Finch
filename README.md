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
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">Download for macOS 27+</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">Download for macOS 14 / 15 / 26</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">All releases</a>
</p>

<p>
  <a href="docs/INSTALL.md">Install guide</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="docs/ROADMAP.md">Roadmap</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">Report a bug</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">Request a feature</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="Latest GitHub release" /></a>
  <a href="docs/INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 and later; compatibility build for macOS 14, 15, and 26" /></a>
  <a href="docs/INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple silicon" /></a>
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

</div>

Finch is a native Mac app built with SwiftUI and AppKit. Hover by the notch to check your focus timer, see when your next meeting starts, or find out whether Codex needs approval. Click to open the workspace and press `Esc` to close it. No account is required, and core data stays on your Mac.

[Install](#download-and-install) · [Get started](#get-started) · [Workspaces](#explore-the-workspaces) · [AI agent bridge](#connect-local-ai-agents) · [Privacy](#permissions-and-privacy) · [Build](#build-from-source)

## Download and install

Open ** → About This Mac** to check your macOS version and chip. Finch **1.0.1 (Build 2)** offers two DMGs for **Apple silicon (arm64)**. Choose the one for your Mac.

| Your Mac | Download |
| --- | --- |
| **macOS 27 or later** | [Main build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg). Requires macOS 27.0 and detects native touch on supported hardware. Packaging and signature checks passed; launch on macOS 27 hardware has yet to be verified. |
| **macOS 26 Tahoe, 15 Sequoia, or 14 Sonoma** | [Compatibility build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg). Requires macOS 14.0 and uses a mouse or trackpad. Launch was verified on macOS 26.6.2; macOS 14 and 15 have yet to be tested on hardware. |
| **Intel Mac or macOS 13 and earlier** | No installer is available for this release. |

Open the DMG, drag `Finch.app` into **Applications**, then open it from there. See the [installation guide](docs/INSTALL.md) for first launch and troubleshooting.

> [!TIP]
> If macOS says this version of Finch isn't compatible, check the table above and download the matching build. Both DMGs contain apps that are ad hoc signed and haven't been notarized by Apple. If macOS can't verify the developer, confirm that the DMG came from the official release and check its [SHA-256 checksum](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt).

## Get started

Finch appears on either side of the notch. On a screen without a notch, turn on the virtual island in **Finch Settings → General**.

| To… | Do this |
| --- | --- |
| **Glance at activity** | Hover over either side to preview music, meetings, the file tray, a timer, or AI agent activity. The sides also show live activity such as playback, an upcoming meeting, or a pending approval. |
| **Open a workspace** | Click either side or a preview card. You can also choose **Toggle Dynamic Island** from the Finch menu bar icon, or swipe down on the island if gestures are enabled. |
| **Switch workspaces or close** | Use the bottom navigation or swipe left or right. With the workspace focused, press `Esc` to close it. You can also click outside or swipe up. |
| **Drop a file** | Drag a file from Finder to the top of the screen, or shake the pointer while dragging to bring up the tray, then drop it in the target. You can change this behavior in **Drop Zone** settings. |

In **Finch Settings**, choose an island style and material, then adjust hover, gestures, and navigation. The interface supports English, Simplified Chinese, Traditional Chinese, and Japanese, and can follow your system language.

## Explore the workspaces

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/workspace.webp"><img src="docs/assets/features/workspace.webp" alt="Finch workspace with a focus timer, volume controls, and system stats" /></a><br />
      <strong>Workspace</strong><br />
      Start a focus timer, adjust volume, and check CPU and memory usage.
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/lyrics.webp"><img src="docs/assets/features/lyrics.webp" alt="Synced lyrics and music playback controls" /></a><br />
      <strong>Lyrics</strong><br />
      Follow synced lyrics and control playback in Spotify or Apple Music.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/calendar.webp"><img src="docs/assets/features/calendar.webp" alt="Monthly calendar, events, and a meeting link" /></a><br />
      <strong>Calendar</strong><br />
      Browse your schedule and join a meeting in one click.
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/tray.webp"><img src="docs/assets/features/tray.webp" alt="File tray, Markdown to PDF conversion, and AirDrop" /></a><br />
      <strong>Tray</strong><br />
      Drop files, convert formats, share over AirDrop, and find items in your clipboard history.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/agents.webp"><img src="docs/assets/features/agents.webp" alt="Codex command approval in the AI Agents workspace" /></a><br />
      <strong>AI Agents</strong><br />
      Watch local agent activity and approve or deny requests from connected tools.
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/widgets.webp"><img src="docs/assets/features/widgets.webp" alt="To-dos, notes, and macOS Shortcuts" /></a><br />
      <strong>Widgets</strong><br />
      Check off tasks, jot down a note, or run a macOS shortcut.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/prompter.webp"><img src="docs/assets/features/prompter.webp" alt="Prompter script, scrolling modes, and speed controls" /></a><br />
      <strong>Prompter</strong><br />
      Import a script and scroll automatically after a countdown, or have the text follow your voice.
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/mirror.webp"><img src="docs/assets/features/mirror.webp" alt="Mirrored camera preview and a warm fill light" /></a><br />
      <strong>Mirror</strong><br />
      Check your camera before a meeting and adjust the screen's fill light.
    </td>
  </tr>
</table>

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

| macOS permission | What Finch uses it for | When it is used |
| --- | --- | --- |
| **Calendar and Reminders** | Read your schedule, add events, and import incomplete tasks. | When you grant access from Calendar or Widgets. |
| **Automation (Apple Events)** | Sync the current track and control playback or volume in Spotify or Apple Music. | When you use Lyrics or the volume control. |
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

- [Installation and first launch](docs/INSTALL.md) covers build selection, checksums, and permissions.
- The [changelog](CHANGELOG.md) records what shipped; the [roadmap](docs/ROADMAP.md) lists ideas under consideration.
- The [contributing guide](CONTRIBUTING.md) explains how to build, test, and submit changes.
- See the [code of conduct](CODE_OF_CONDUCT.md) and the [accessibility statement](ACCESSIBILITY.md). Follow the [security policy](SECURITY.md) to report a vulnerability privately.

[MIT + NO CLAUDE](LICENSE) is a custom MIT-based license. It prohibits using covered Finch code or documentation with Anthropic’s Claude models. [MIT permissions](docs/licenses/legacy-mit.txt) granted for earlier versions remain in effect.

<p align="center">
  <a href="https://x.com/imjoyayim">Follow @imjoyayim on X</a> ·
  <a href="https://xhslink.com/o/7MCxjIFIQDg">Follow @Joya乔亚言 on Xiaohongshu</a>
</p>

<p align="center">
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="Commit activity for the past month" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="Latest commit" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="Closed issues" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="Total release downloads" /></a>
</p>
