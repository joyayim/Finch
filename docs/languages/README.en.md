<div align="center">

<img src="../../finch-logo.jpeg" alt="Finch logo" width="192" />

<h1>Finch for Mac</h1>

<p>A native workspace for your Mac notch, with music, calendars, files, and local AI agents within reach.</p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">Download for macOS 27</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">Download for macOS 14 / 15 / 26</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">All releases</a>
</p>

<p>
  <a href="../INSTALL.md">Install guide</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">Report a bug</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">Request a feature</a> ·
  <a href="../../CHANGELOG.md">Changelog</a> ·
  <a href="../ROADMAP.md">Roadmap</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="Latest GitHub release" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 and later; compatibility build for macOS 14, 15, and 26" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple silicon" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

<p>
  <a href="https://x.com/imjoyayim"><img src="../assets/badges/follow-x.svg" alt="Follow @imjoyayim on X" /></a>
  <a href="https://xhslink.com/o/7MCxjIFIQDg"><img src="../assets/badges/follow-xiaohongshu.svg" alt="Follow @Joya乔亚言 on Xiaohongshu" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="Commit activity for the past month" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="Latest commit" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="Closed issues" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="Total release downloads" /></a>
</p>

<p>
  <kbd><strong>English</strong></kbd>
  <a href="../../README.md"><kbd>简体中文</kbd></a>
  <a href="README.ja.md"><kbd>日本語</kbd></a>
  <a href="README.ko.md"><kbd>한국어</kbd></a>
</p>

</div>

## Download and install

**Finch 1.0.1 (Build 2)** has two downloads. Open ** → About This Mac** to check your macOS version and chip.

| Your Mac | Choose this download |
| --- | --- |
| **Apple silicon · macOS 27 or later** | [Main build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg). Requires macOS 27 and can detect native touch on supported hardware. The installer and app were verified; this build has not been launched on a Mac running macOS 27. |
| **Apple silicon · macOS 26 Tahoe, 15 Sequoia, or 14 Sonoma** | [Compatibility build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg). Use a mouse or trackpad. Launch verified on macOS 26.6.2; macOS 14 and 15 have not been tested on hardware. |
| **Intel Mac or macOS 13 and earlier** | No installer is available. |

Open the DMG, drag `Finch.app` into **Applications**, then open it from there. If Finder says the app needs a different macOS version, check the table and download the matching DMG. Both apps are ad-hoc signed and are not notarized by Apple. See the [installation guide](../INSTALL.md) for help with launch messages and [SHA-256 checksums](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt).

## What you can do with Finch

Hover near the notch to see a preview. Click to open the full workspace, then press `Esc` to close it. Choose a workspace from the navigation bar at the bottom.

| Workspace | What it does |
| --- | --- |
| **Finch** | Start a Pomodoro timer, adjust volume, and view CPU, memory, and a mini calendar. |
| **Lyrics** | See synced lyrics, cover art, and playback controls for Spotify or Apple Music. |
| **Calendar** | Browse events and open meeting links from your calendar. |
| **Tray** | Drop files for quick access, share via AirDrop, convert formats, or search clipboard history. |
| **AI Agents** | See local coding agent activity and respond to approval requests from connected tools. |
| **Widgets** | Keep notes and to-dos, sync Reminders, and run local Shortcuts. |
| **Prompter** | Import scripts and read with a timer or voice-following scroll. |
| **Mirror** | Preview the front camera with mirrored video and adjustable fill light. |

The app interface supports English, Simplified Chinese, Traditional Chinese, and Japanese. It can also follow the system language. The Korean translation is for this README.

## Permissions and privacy

Finch requires no account and sends no telemetry. Core data stays in `~/Library/Application Support/Finch/`. Matching lyrics and artwork can use network requests to Apple iTunes and LRCLIB. The calendar, reminders, automation, camera, and microphone permissions are used by their corresponding features. The AI agent bridge listens on `127.0.0.1:27182`, which is accessible from the local Mac only.

## Docs and contributing

- [Installation and first run](../INSTALL.md) explains the download options, checksums, and macOS permissions.
- [Changelog](../../CHANGELOG.md) records what shipped. The [roadmap](../ROADMAP.md) lists ideas under consideration.
- [Contributing](../../CONTRIBUTING.md) explains how to build and test Finch with Xcode and Swift.

See the [code of conduct](../../CODE_OF_CONDUCT.md) for community expectations, the [accessibility statement](../../ACCESSIBILITY.md) for known barriers and feedback, and the [security policy](../../SECURITY.md) for private vulnerability reporting.

[MIT + NO CLAUDE](../../LICENSE) is a custom MIT-based license. It prohibits using covered Finch code or documentation as input to Anthropic’s Claude models or for training, fine-tuning, or evaluating them. [MIT permissions](../licenses/legacy-mit.txt) already granted for earlier versions remain in effect.
