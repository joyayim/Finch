<div align="center">

<h1>Finch for Mac</h1>

<p><strong>把工作台放在 Mac 屏幕顶部。</strong><br />查看正在播放的歌曲、加入下一场会议、拖放文件或回复本地 AI 代理，都不用离开手头的工作。</p>

<p>
  <a href="../../README.md"><kbd>English</kbd></a>
  <kbd><strong>简体中文</strong></kbd>
  <a href="README.ja.md"><kbd>日本語</kbd></a>
  <a href="README.ko.md"><kbd>한국어</kbd></a>
</p>

<p><img src="../assets/readme/hero-zh-CN.png" alt="Finch for Mac：把音乐、日历、文件仓和本地 AI 代理放进同一个工作台" width="960" /></p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">下载 macOS 27 及更新版本安装包</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">下载 macOS 14 / 15 / 26 安装包</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">所有发行版</a>
</p>

<p>
  <a href="../INSTALL.md#中文安装指南">安装指南</a> ·
  <a href="../../CHANGELOG.md#中文更新日志">更新日志</a> ·
  <a href="../ROADMAP.md#中文路线图">路线图</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">报告问题</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">提出功能建议</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub 最新发行版" /></a>
  <a href="../INSTALL.md#中文安装指南"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 及更新版本；兼容 macOS 14、15 和 26" /></a>
  <a href="../INSTALL.md#中文安装指南"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple 芯片" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

</div>

Finch 是用 SwiftUI 和 AppKit 构建的原生 Mac 应用。把鼠标移到屏幕刘海旁，就能查看专注倒计时、下一场会议时间，或者看看 Codex 是否在等待审批。点击展开工作台，按 `Esc` 收起。无需注册账号，核心数据保存在你的 Mac 上。

[下载安装](#下载与安装) · [快速上手](#快速上手) · [工作台](#探索工作台) · [AI 代理桥接](#接入本地-ai-代理) · [隐私](#权限与隐私) · [构建](#从源码构建)

## 下载与安装

打开 ** → 关于本机**，查看 macOS 版本和芯片。Finch **1.0.1（Build 2）** 为搭载 **Apple 芯片（arm64）** 的 Mac 提供两个 DMG，请选择与你的 Mac 匹配的安装包。

| 你的 Mac | 下载 |
| --- | --- |
| **macOS 27 或更新版本** | [主版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)。最低要求 macOS 27.0，可在支持的硬件上检测原生触屏。已通过打包和签名检查，尚未在 macOS 27 实机验证启动。 |
| **macOS 26 Tahoe、15 Sequoia 或 14 Sonoma** | [兼容版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)。最低要求 macOS 14.0，使用鼠标或触控板操作。已在 macOS 26.6.2 上验证启动，尚未在 macOS 14 和 15 实机测试。 |
| **Intel Mac，或 macOS 13 及更早版本** | 此发行版没有适用的安装包。 |

打开 DMG，将 `Finch.app` 拖入 **应用程序**，再从那里打开。有关首次启动和故障排查，请参阅[安装指南](../INSTALL.md#中文安装指南)。

> [!TIP]
> 如果 macOS 提示此版本的 Finch 不兼容，请按上表重新下载合适的安装包。两个 DMG 中的应用均采用临时签名（ad hoc），未经 Apple 公证。如果 macOS 无法验证开发者，请确认 DMG 来自官方发行页，并核对 [SHA-256 校验值](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)。

## 快速上手

Finch 会出现在屏幕刘海两侧。没有刘海的屏幕可以在 **Finch 设置 → 通用** 中开启虚拟灵动岛。

| 你想做什么 | 怎么操作 |
| --- | --- |
| **扫一眼当前状态** | 将鼠标悬停在任意一侧，预览音乐、会议、文件仓、计时或 AI 代理活动。两侧也会实时显示播放中、会议临近或有待审批请求等状态。 |
| **打开工作台** | 点击任意一侧或预览卡片。也可点击 Finch 菜单栏图标，选择 **展开 / 收起灵动岛**；开启手势后，可以在灵动岛上向下滑动。 |
| **切换或收起工作台** | 使用底部导航栏，或左右滑动切换。工作台获得焦点时，按 `Esc` 收起，也可以点击外部或向上滑动。 |
| **拖入文件** | 从访达把文件拖到屏幕顶部，或在拖动时摇动指针唤出文件仓，然后松手放入接收区。可在 **拖放区** 设置中调整这一操作。 |

在 **Finch 设置** 中可选择灵动岛样式和材质，并调整悬停、手势和导航。应用界面支持英语、简体中文、繁体中文和日语，也可跟随系统语言。

## 探索工作台

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/workspace.webp"><img src="../assets/features/workspace.webp" alt="显示专注计时器、音量控制和系统状态的 Finch 工作台" /></a><br />
      <strong>工作台</strong><br />
      开始专注计时、调节音量，查看 CPU 和内存占用。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/lyrics.webp"><img src="../assets/features/lyrics.webp" alt="同步歌词和音乐播放控制" /></a><br />
      <strong>歌词</strong><br />
      实时显示同步歌词，还可以控制 Spotify 或 Apple Music 播放。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/calendar.webp"><img src="../assets/features/calendar.webp" alt="月历、日程和会议链接" /></a><br />
      <strong>日历</strong><br />
      浏览日程，一键加入会议。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/tray.webp"><img src="../assets/features/tray.webp" alt="文件仓、Markdown 转 PDF 和 AirDrop" /></a><br />
      <strong>文件仓</strong><br />
      拖入文件、转换格式、通过 AirDrop 分享，也能查找剪贴板历史。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/agents.webp"><img src="../assets/features/agents.webp" alt="AI 代理工作台中的 Codex 命令审批" /></a><br />
      <strong>AI 代理</strong><br />
      查看本地代理动态，批准或拒绝已接入工具的请求。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/widgets.webp"><img src="../assets/features/widgets.webp" alt="待办、笔记和 macOS 快捷指令" /></a><br />
      <strong>小组件</strong><br />
      勾掉待办、随手记几笔，或运行 macOS 快捷指令。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/prompter.webp"><img src="../assets/features/prompter.webp" alt="提词文稿、滚动模式和速度控制" /></a><br />
      <strong>提词器</strong><br />
      导入文稿，倒计时后自动滚动，也可以让文字跟着你的声音滚动。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/mirror.webp"><img src="../assets/features/mirror.webp" alt="镜像摄像头预览和暖色补光" /></a><br />
      <strong>镜子</strong><br />
      会前检查摄像头画面，并调节屏幕补光。
    </td>
  </tr>
</table>

## 接入本地 AI 代理

Finch 默认监听 `http://127.0.0.1:27182`。通过调用 [`finch-hook.sh`](../../Scripts/finch-hook.sh) 或直接向桥接服务发送事件，可以接入 OpenAI Codex、Claude Code 或终端脚本。灵动岛会显示活动和用量，也能为需要确认的请求打开审批卡片。

```mermaid
flowchart LR
    CLI["本地 AI 代理或脚本"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch 桥接服务"]
    Bridge -->|"活动和用量"| Island["灵动岛和 AI 代理工作台"]
    Bridge -->|"等待审批 (wait: true)"| Card["审批卡片：批准或拒绝"]
    Card -->|"JSON 决定"| CLI
```

```bash
# 检查桥接服务状态
./Scripts/finch-hook.sh health

# 上报会话活动
./Scripts/finch-hook.sh event "Codex" "main" "running_tool" "Running swift test..." 32000

# 等待用户在 Finch 中作出审批决定
./Scripts/finch-hook.sh approve "Codex" "Bash" "swift test" "$PWD"

# 用示例数值上报用量
./Scripts/finch-hook.sh usage "Codex" 0.35 0.22 "2h until reset"
```

如果 **Finch 设置 → AI 代理** 显示备用端口 `27183`，请加上 `FINCH_PORT=27183` 再运行脚本。`approve` 会把审批决定返回给调用方，由调用方决定是否继续。

## 权限与隐私

Finch 无需账号，也不发送遥测数据。核心数据存放在 `~/Library/Application Support/Finch/`，歌词缓存存放在 `~/Library/Caches/Finch/Lyrics/`。Finch 向 Apple iTunes 查询音乐元数据和封面，向 LRCLIB 查询歌词。这些查询需要联网。

| macOS 权限 | Finch 用它做什么 | 何时使用 |
| --- | --- | --- |
| **日历与提醒事项** | 读取日程、添加事件并导入未完成的待办。 | 在日历或小组件中授权时。 |
| **自动化（Apple Events）** | 同步 Spotify 或 Apple Music 的当前曲目，并控制播放或音量。 | 使用歌词或音量控制时。 |
| **摄像头** | 显示实时镜像预览。 | 仅在镜子工作台打开时使用。离开镜子或收起工作台后，摄像头会关闭。 |
| **麦克风** | 在本地测量麦克风音量，让提词器的语音跟随模式响应你的声音。 | 仅在开启语音跟随时使用。Finch 不会录制或保存音频。 |

## 从源码构建

需要一台搭载 **Apple 芯片的 Mac**、**Swift 6.4** 和**带 macOS 27 SDK 的 Xcode**。两种部署目标使用同一套工具链。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 使用 macOS 14 兼容目标运行测试
FINCH_DEPLOYMENT=macos14 swift test

# 构建 macOS 27 主版
./Scripts/build_app.sh

# macOS 26、15 或 14 请改用：FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh
open build/Finch.app
```

<details>
<summary><strong>打包、签名和公证发行版</strong></summary>

```bash
# 打包 macOS 27 主版
./Scripts/package_release_dmg.sh

# 打包最低支持 macOS 14 的兼容版
FINCH_DEPLOYMENT=macos14 ./Scripts/package_release_dmg.sh

# 使用 Developer ID 和强化运行时签名，再提交公证
APP_VERSION="1.0.1" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

相关文件：[权限清单](../../Packaging/Finch.entitlements)、[品牌标志原图](../../finch-logo.jpeg)、[macOS 应用图标](../../Packaging/AppIcon.icns)、[构建脚本](../../Scripts/build_app.sh)和[打包脚本](../../Scripts/package_release_dmg.sh)。

</details>

## 常见问题

- **Finch 提示与当前 macOS 不兼容。** 在 **关于本机** 中查看系统版本和芯片，再从[下载表](#下载与安装)选择对应的安装包。
- **看不到我的会议。** 打开 Finch 的 **日历** 工作台并授权，或查看 **系统设置 → 隐私与安全性 → 日历**。
- **歌词没有随歌曲同步。** 在 Spotify 或 Apple Music 桌面应用中播放歌曲。如果 macOS 提示需要自动化权限，请选择允许。
- **灵动岛和屏幕位置没对齐。** 点击菜单栏图标或右键点击灵动岛，打开 **Finch 设置**，调整上边距、刘海避让宽度和悬停延迟。

## 文档与参与贡献

- [安装与首次启动](../INSTALL.md#中文安装指南)说明如何选择安装包、核对校验值和授权。
- [更新日志](../../CHANGELOG.md#中文更新日志)记录已发布的改动，[路线图](../ROADMAP.md#中文路线图)列出正在考虑的想法。
- [贡献指南](../../CONTRIBUTING.md)说明如何构建、测试和提交改动。
- 参阅[社区行为准则](../../CODE_OF_CONDUCT.md)和[无障碍说明](../../ACCESSIBILITY.md#finch-无障碍说明)。如果发现安全漏洞，请按照[安全政策](../../SECURITY.md#报告安全问题)私下报告。

[MIT + NO CLAUDE](../../LICENSE) 是基于 MIT 的自定义许可证。它禁止将许可证涵盖的 Finch 代码或文档用于 Anthropic 的 Claude 模型。早期版本已授予的 [MIT 权利](../licenses/legacy-mit.txt)继续有效。

<p align="center">
  <a href="https://x.com/imjoyayim">在 X 关注 @imjoyayim</a> ·
  <a href="https://xhslink.com/o/7MCxjIFIQDg">在小红书关注 @Joya乔亚言</a>
</p>

<p align="center">
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="过去一个月的提交活动" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="最近一次提交" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="已关闭的问题" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="发行版累计下载量" /></a>
</p>
