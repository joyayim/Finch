# Finch changelog

[中文更新日志](#中文更新日志) · [Project home](README.md) · [Install guide](docs/INSTALL.md) · [Roadmap](docs/ROADMAP.md) · [GitHub releases](https://github.com/joyayim/Finch/releases)

## [1.0.1](https://github.com/joyayim/Finch/releases/tag/v1.0.1) · Build 2

- Split the Apple silicon downloads into a **macOS 27 main build** and a **macOS 14+ compatibility build** for Sonoma 14, Sequoia 15, and Tahoe 26. The main build detects native touch on supported hardware; the compatibility build skips that detection on older systems.
- Added app language preferences for English, Simplified Chinese, Traditional Chinese, and Japanese, including a **System Default** setting.
- Expanded Finch Settings with a dedicated window for appearance, gestures, live activities, the tray, AI agents, and permissions.
- Added local session activity summaries for Antigravity, Claude Code, and Codex in the AI Agents workspace.

See the [v1.0.1 release notes](docs/releases/v1.0.1.md) for package names and the systems verified for this release.

## [1.0.0](https://github.com/joyayim/Finch/releases/tag/v1.0.0)

First open-source release. It introduced Finch's island workspace with media and lyrics, Calendar, Tray and clipboard history, AI agent status and approvals, Widgets, Prompter, and Mirror.

## 中文更新日志

[English](#finch-changelog) · [项目主页](README.md) · [安装指南](docs/INSTALL.md#中文安装指南) · [路线图](docs/ROADMAP.md#中文路线图)

### [1.0.1](https://github.com/joyayim/Finch/releases/tag/v1.0.1) · Build 2

- 同一版本提供两个 Apple 芯片安装包：**macOS 27 主版**和面向 **macOS 14 Sonoma、15 Sequoia、26 Tahoe 的兼容版**。主版在支持的硬件上检测原生触屏；兼容版在这些旧系统上跳过触屏检测。
- 新增简体中文、繁体中文、英语、日语和「跟随系统」语言选项。
- 增加独立设置窗口，可配置外观、手势、实时活动、文件仓、AI 代理和权限。
- AI 代理工作台新增 Antigravity、Claude Code 和 Codex 的本地会话动态摘要。

安装包名称和实机验证范围见 [v1.0.1 发行说明](docs/releases/v1.0.1.md)。

### [1.0.0](https://github.com/joyayim/Finch/releases/tag/v1.0.0)

首个开源版本，推出灵动岛工作台，包括媒体与歌词、日历、文件仓与剪贴板历史、AI 代理状态与审批、小组件、提词器和镜子。
