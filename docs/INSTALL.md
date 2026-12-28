# Install Finch

[中文安装指南](#中文安装指南) · [Project home](../README.md) · [Release notes](releases/v1.0.1.md) · [Report an installation issue](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml)

## Choose a download

Open **Apple menu → About This Mac** and check your macOS version and chip. Finch v1.0.1 (Build 2) has two downloads for Apple silicon (arm64). You only need one.

| Your Mac | Download | Requirements |
| --- | --- | --- |
| macOS 27 or later | [macOS 27 main build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg) | Requires macOS 27.0. Detects native touch on supported hardware. |
| macOS 26 Tahoe, macOS 15 Sequoia, or macOS 14 Sonoma | [macOS 14+ compatibility build](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg) | Requires macOS 14.0. On these systems, use a mouse or trackpad. |
| Intel Mac, or macOS 13 or earlier | No installer available | Neither download supports this configuration. |

The compatibility build was launched from the release DMG on macOS 26.6.2. macOS 14 and 15 have not been tested on physical machines. The main build passed packaging, signature, and deployment target checks; it has not been run on a macOS 27 machine.

## Install or replace Finch

1. Download the matching DMG from the [v1.0.1 release](https://github.com/joyayim/Finch/releases/tag/v1.0.1).
2. If you already have Finch running, choose **Quit Finch** from its menu bar menu.
3. Open the DMG, drag `Finch.app` into **Applications**, and replace the older copy if Finder asks.
4. Open Finch from **Applications** and look for the Finch icon in the menu bar. Choose **Toggle Dynamic Island** to open the workspace, or click one side of the island. Press `Esc` to collapse the workspace.
5. To change the interface language, open the Finch menu and choose **Language**. The app supports English, Simplified Chinese, Traditional Chinese, and Japanese.

## If Finch won't open

- **“This version of the application cannot be used with this version of macOS.”** On macOS 26, 15, or 14, replace the macOS 27 build with the compatibility build. On an Intel Mac or a Mac running macOS 13 or earlier, there is no compatible DMG for v1.0.1.
- **macOS cannot verify the developer.** The v1.0.1 apps are ad hoc signed and have not been notarized by Apple. Confirm that you downloaded the DMG from the official release and check its SHA-256 sum before deciding whether to open it. Apple explains the **Open Anyway** option in [Safely open apps on your Mac](https://support.apple.com/en-us/102445).
- **Checksums don't match.** Delete the download and get a fresh copy from the release page. To check the file, run `shasum -a 256` on the DMG and compare its output to the matching filename in [SHA256SUMS.txt](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt).

## Permissions and first use

| Feature | What to do |
| --- | --- |
| Calendar | Open **Calendar** in Finch and grant Calendar access to see meetings. |
| Reminders | In **Widgets**, use the Reminders sync action to grant access and import incomplete tasks. |
| Media | Play a track in the Spotify or Apple Music desktop app. Allow Automation access if macOS prompts you. Lyrics and artwork lookups require internet access. |
| Mirror | Open **Mirror** and allow Camera access. Finch stops the preview when you leave Mirror. |
| Prompter | Enable **Voice Follow** and allow Microphone access if you want the text to react to your voice. Finch uses microphone levels without recording audio. |

To review existing grants, use **Finch Settings → Access** or **System Settings → Privacy & Security**. When reporting a problem, include your Mac chip, full macOS version, Finch version, the DMG filename, and the exact message.

## 中文安装指南

[English](#install-finch) · [项目主页](../README.md) · [发行说明](releases/v1.0.1.md) · [报告安装问题](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml)

### 选择安装包

打开 ** → 关于本机**，查看 macOS 版本和芯片。Finch v1.0.1（Build 2）有两个 Apple 芯片（arm64）安装包，只需下载其中一个。

| 你的系统 | 下载 |
| --- | --- |
| macOS 27 或更新版本 | [macOS 27 主版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)，最低要求 macOS 27.0，在支持的硬件上检测原生触屏。 |
| macOS 26 Tahoe、15 Sequoia 或 14 Sonoma | [macOS 14+ 兼容版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)，最低要求 macOS 14.0，在这些系统上用鼠标或触控板操作。 |
| Intel Mac，或 macOS 13 及更早版本 | 暂无适用安装包。 |

兼容版已在 macOS 26.6.2 上从发布的 DMG 验证启动，尚未在 macOS 14 和 15 实机验证。主版已通过打包、签名和最低系统版本检查，尚未在 macOS 27 实机运行。

### 安装与首次打开

1. 从上表下载对应的 DMG。如果 Finch 已在运行，先从菜单栏选择 **退出 Finch**。
2. 打开 DMG，将 `Finch.app` 拖到 **应用程序** 文件夹；升级时按访达提示替换旧版。
3. 从 **应用程序** 打开 Finch。点击灵动岛一侧，或在 Finch 菜单栏菜单里选择 **展开 / 收起灵动岛**。按 `Esc` 可收起。
4. 在 Finch 菜单中选择 **界面语言**，可切换简体中文、繁体中文、英语和日语，也可跟随系统。

### 常见问题

- **提示「这个版本不能与此版本的 macOS 配合使用」：** 在「关于本机」核对系统版本和芯片。macOS 26、15 或 14 请换用兼容版。
- **无法验证开发者：** v1.0.1 使用临时签名，未经 Apple 公证。先确认从[正式发布页](https://github.com/joyayim/Finch/releases/tag/v1.0.1)下载，并用 `shasum -a 256` 计算 DMG 的校验值，与[校验文件](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)中对应文件名的记录对比。如果不匹配，请重新下载。关于「仍要打开」，见 Apple 的[在 Mac 上安全地打开 App](https://support.apple.com/zh-cn/102445)。
- **日历、音乐或镜子没有内容：** 日历需要在 Finch 内授权；「小组件」同步待办需要提醒事项权限；歌词与封面查询需要联网，Spotify 或 Apple Music 可能需要自动化权限；「镜子」需要摄像头权限，切走后即停用。只有开启提词器的「语音跟随」时才需要麦克风，Finch 不录音。可在 **Finch 设置 → 授权** 或 **系统设置 → 隐私与安全性** 查看。

反馈安装问题时，请附上 Mac 芯片、完整的 macOS 版本、Finch 版本、DMG 文件名和原始报错。
