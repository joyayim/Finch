<div align="center">

<img src="finch-logo.jpeg" alt="Finch Logo" width="192" />

<h1>Finch for Mac</h1>

<p>把 Mac 菜单栏旁的空间变成随手可用的工作台。悬停看进度，点击看详情；跟唱、入会、传文件、审批，都能在这里完成。</p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">下载 macOS 27 主版</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">下载 macOS 14 / 15 / 26 兼容版</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">所有发行版</a>
</p>

<p>
  <a href="docs/INSTALL.md#中文安装指南">安装指南</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">报告问题</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">功能建议</a> ·
  <a href="CHANGELOG.md#中文更新日志">更新日志</a> ·
  <a href="docs/ROADMAP.md#中文路线图">路线图</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub 最新版本" /></a>
  <a href="docs/INSTALL.md#中文安装指南"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 及以上主版；macOS 14、15 和 26 兼容版" /></a>
  <a href="docs/INSTALL.md#中文安装指南"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple 芯片" /></a>
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

<p>
  <a href="https://x.com/imjoyayim"><img src="docs/assets/badges/follow-x.svg" alt="在 X 关注 @imjoyayim" /></a>
  <a href="https://xhslink.com/o/7MCxjIFIQDg"><img src="docs/assets/badges/follow-xiaohongshu.svg" alt="在小红书关注 @Joya乔亚言" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="过去一个月的提交活动" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="最近一次提交" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="已关闭的 Issues" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="发行版累计下载量" /></a>
</p>

<p>
  <a href="docs/languages/README.en.md"><kbd>English</kbd></a>
  <kbd><strong>简体中文</strong></kbd>
  <a href="docs/languages/README.ja.md"><kbd>日本語</kbd></a>
  <a href="docs/languages/README.ko.md"><kbd>한국어</kbd></a>
</p>

</div>


<p align="center"><img src="docs/assets/finch-readme-banner.png" alt="Finch 品牌图：音乐、日历、文件仓和 AI 代理工作台" width="960" /></p>

Finch 是用 SwiftUI 和 AppKit 构建的原生 Mac 应用。把鼠标移到屏幕顶部，就能扫一眼专注还剩多久、下一场会几点开始，或者 Codex 有没有在等你审批。要继续操作，点一下就能展开对应工作台，用完按 `Esc` 收起。核心数据保存在本机，无需注册账号。

[上手操作](#从悬停到展开) · [八个工作台](#功能详解) · [外观与设置](#外观与设置) · [AI 代理接入](#-ai-代理本地桥接) · [权限与隐私](#-权限与隐私)

## 📦 下载与安装

### 选择与你的 Mac 匹配的安装包

**Finch 1.0.1（Build 2）** 提供两个安装包。先打开 ** → 关于本机**，查看 macOS 版本和芯片。

| 你的系统 | 选择 v1.0.1 安装包 |
| :--- | :--- |
| **macOS 27 或更新** | [macOS 27 主版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)。最低要求 macOS 27；在支持的硬件上使用原生触屏检测；已完成构建和安装包检查，尚未实机验证。 |
| **macOS 26 Tahoe、15 Sequoia 或 14 Sonoma** | [macOS 14+ 兼容版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)。最低要求 macOS 14，使用鼠标或触控板操作；macOS 26.6.2 已实机验证启动，14 和 15 尚未实机验证。 |
| **macOS 13 或更早，或 Intel Mac** | 本次没有适用的安装包。 |

两个 DMG 均为 **Apple Silicon（arm64）**。打开选好的镜像，将 `Finch.app` 拖入「应用程序」，然后从「应用程序」打开 Finch。更多步骤见[安装指南](docs/INSTALL.md#中文安装指南)。

> [!TIP]
> 如果提示「这个版本不能与此版本的 macOS 配合使用」，请回到上表确认安装包。macOS 26、15 和 14 需要兼容版。发行包采用临时签名（ad-hoc），未经 Apple 公证；如果提示「无法验证开发者」，请先确认下载来源并核对 [SHA-256](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)。

开发者可[从源码构建](#-源码构建与发布)。

## 从悬停到展开

打开 Finch 后，屏幕顶部会出现灵动岛两翼。有物理刘海时，Finch 的交互区在刘海两侧；用 Mac mini 或无刘海显示器，也可以在 **Finch 设置 → 通用** 启用并调整虚拟灵动岛。

| 你想做什么 | 怎么操作 |
| :--- | :--- |
| **扫一眼状态** | 悬停左翼或右翼，根据当前活动查看歌曲、会议、文件仓、计时或 AI 代理预览。正在播放、会议临近或代理请求审批时，两翼会显示相应状态。 |
| **打开完整工作台** | 点击一侧或预览卡。也可以从 Finch 菜单栏图标选择「展开 / 收起灵动岛」。开启手势后，可在岛上向下滑展开。 |
| **切换或收起** | 点击底部导航栏；也可用左右滑动切换。工作台有焦点时按 `Esc` 收起，或点击外部、使用向上滑动手势。 |
| **放入一个文件** | 从访达拖到屏幕顶部，或拖动时轻摇鼠标唤出文件仓，再把文件松到接收区。拖拽开关可在「拖放区」设置。 |

## 功能详解

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/workspace.webp"><img src="docs/assets/features/workspace.webp" alt="专注计时、音量调节和系统状态" /></a><br />
      <strong>Finch 工作台</strong><br />
      开一轮番茄钟，顺手调音量、看 CPU 和内存。
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/lyrics.webp"><img src="docs/assets/features/lyrics.webp" alt="Spotify 或 Apple Music 同步歌词和播放控制" /></a><br />
      <strong>歌词</strong><br />
      同步显示 Spotify 或 Apple Music 歌词，随手切歌。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/calendar.webp"><img src="docs/assets/features/calendar.webp" alt="月历、日程和视频会议入口" /></a><br />
      <strong>日历</strong><br />
      查看日程，在会议开始时一键加入。
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/tray.webp"><img src="docs/assets/features/tray.webp" alt="文件口袋、Markdown 转 PDF 和 AirDrop" /></a><br />
      <strong>文件仓</strong><br />
      拖入文件、转格式、用 AirDrop 分享，还能查剪贴板。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/agents.webp"><img src="docs/assets/features/agents.webp" alt="Codex 命令审批卡片" /></a><br />
      <strong>AI 代理</strong><br />
      查看本机代理进度，批准或拒绝已接入工具的请求。
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/widgets.webp"><img src="docs/assets/features/widgets.webp" alt="待办、随手记和 macOS 快捷指令" /></a><br />
      <strong>小组件</strong><br />
      勾待办、记几行字，或直接运行 Mac 快捷指令。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/assets/features/prompter.webp"><img src="docs/assets/features/prompter.webp" alt="文稿、滚动模式和速度控制" /></a><br />
      <strong>提词器</strong><br />
      导入文稿，倒计时后自动滚动，也能跟随语音。
    </td>
    <td width="50%" valign="top">
      <a href="docs/assets/features/mirror.webp"><img src="docs/assets/features/mirror.webp" alt="示例镜像预览和暖光补光环" /></a><br />
      <strong>镜子</strong><br />
      会前看看镜头效果，再选一档屏幕补光。
    </td>
  </tr>
</table>

## 外观与设置

在 **Finch 设置**里切换融黑、双岛或隐形样式，选择材质，调整悬停、手势和导航栏。无刘海的显示器也能启用虚拟灵动岛。

## 🤖 AI 代理本地桥接

Finch 运行时默认在本机回环地址 `http://127.0.0.1:27182` 监听。要把 Claude Code、OpenAI Codex 或自己的终端脚本接入审批和用量展示，需要让客户端调用 Hook 或向桥接服务发送事件。

```mermaid
flowchart LR
    CLI["终端 AI 代理 / finch-hook.sh"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch AIAgentBridgeService"]
    Bridge -->|"实时状态 / 配额"| Island["灵动岛双翼 & AI 代理面板"]
    Bridge -->|"阻塞等待审批 (wait: true)"| Peek["灵动岛审批卡片（批准 / 拒绝）"]
    Peek -->|"返回 JSON 决策"| CLI
```

```bash
# 健康检查
./Scripts/finch-hook.sh health

# 上报代理会话状态
./Scripts/finch-hook.sh event "Codex" "main" "running_tool" "Running swift test..." 32000

# 阻塞等待用户在灵动岛点击「批准」或「拒绝」
./Scripts/finch-hook.sh approve "Codex" "Bash" "swift test" "$PWD"

# 上报配额进度（下方为示例数值）
./Scripts/finch-hook.sh usage "Codex" 0.35 0.22 "2h 后重置"
```

如果 **Finch 设置 → AI 代理** 显示的是备用端口 `27183`，运行脚本时加上 `FINCH_PORT=27183`。`approve` 返回你的决定，由调用方决定是否继续执行命令。

---

## 🔒 权限与隐私

Finch 无账号、无遥测，工作台与用户数据保存在本机：`~/Library/Application Support/Finch/`（歌词缓存位于 `~/Library/Caches/Finch/Lyrics/`）。为匹配歌词和专辑封面，Finch 会向 Apple iTunes 查询音乐元数据，并向 LRCLIB 查询歌词；这些查询需要网络连接。

| 系统权限 | 用途 | 启用时机 |
| :--- | :--- | :--- |
| **日历 / 提醒事项** | 读取系统日程、添加事件，以及导入未完成待办 | 在日历或小组件里主动授权时 |
| **自动化（AppleEvents）** | 与 Spotify / Apple Music 同步曲目与调节音量 | 使用歌词或音量滑块时 |
| **摄像头** | 「镜子」页面实时水平镜像 | 仅在「镜子」工作台展开期间开启，离开页面或收起工作台时关闭 |
| **麦克风** | 提词器「语音跟随」本地实时计算音量起伏 | 仅开启语音跟随时启用，不录音、不落盘 |

---

## 🛠 源码构建与发布

**环境要求**：Apple Silicon Mac、Swift 6.4 和带 macOS 27 SDK 的 Xcode。两种部署目标使用同一套工具链。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 在 macOS 14 兼容目标下运行测试
FINCH_DEPLOYMENT=macos14 swift test

# 默认构建 macOS 27 主版
./Scripts/build_app.sh

# macOS 26、15、14 请改用：FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh
open build/Finch.app
```

<details>
<summary><strong>维护者打包 DMG 与 Apple Developer ID 公证命令（点击展开）</strong></summary>

```bash
# 打包 macOS 27 主版（默认）
./Scripts/package_release_dmg.sh

# 打包最低支持 macOS 14 的兼容版
FINCH_DEPLOYMENT=macos14 ./Scripts/package_release_dmg.sh

# 使用 Apple Developer ID 证书 + Hardened Runtime 签名并自动提交公证
APP_VERSION="1.0.1" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

权限清单位于 [`Packaging/Finch.entitlements`](Packaging/Finch.entitlements)，品牌原图是 [`finch-logo.jpeg`](finch-logo.jpeg)，macOS 应用图标位于 [`Packaging/AppIcon.icns`](Packaging/AppIcon.icns)，构建脚本位于 [`Scripts/build_app.sh`](Scripts/build_app.sh) 与 [`Scripts/package_release_dmg.sh`](Scripts/package_release_dmg.sh)。

</details>

---

## ❓ 常见问题

- **首次打开提示「这个版本不能与此版本的 macOS 配合使用」？**
  在「关于本机」确认系统和芯片，再按[下载表](#-下载与安装)选择安装包。
- **日历里没有显示我的会议？**
  点击灵动岛「日历」页顶部的 **「授权日历」**（或在 **系统设置 → 隐私与安全性 → 日历** 勾选 Finch）。
- **歌词页没有同步到正在播放的歌？**
  目前支持原生 **Spotify** 与 **Apple Music**；若首次弹出自动化控制权限提示，请点击「允许」。
- **如何调整灵动岛避让宽度或位置？**
  点击菜单栏右上角 Finch 图标（或右键灵动岛）→ **Finch 设置…** 即可微调上边距、系统灵动岛避让宽度与悬停延迟。

---

## 文档与参与

- [安装指南与首次启动](docs/INSTALL.md#中文安装指南)：选择安装包、校验下载、排查启动和权限问题。
- [更新日志](CHANGELOG.md#中文更新日志) · [项目路线图](docs/ROADMAP.md#中文路线图)：查看已发布内容和正在考虑的方向。路线图不承诺具体版本或日期。
- [贡献指南](CONTRIBUTING.md)：了解如何本地构建、测试和提交改动。

[MIT + NO CLAUDE](LICENSE) 是基于 MIT 的自定义许可证。它禁止将适用的 Finch 代码或文档交给 Anthropic 的 Claude 模型处理，或用于训练、微调和评估这些模型。旧版本已授予的 [MIT 权利](docs/licenses/legacy-mit.txt)继续有效。

欢迎[报告问题](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml)或[提出功能建议](https://github.com/joyayim/Finch/issues/new?template=feature_request.yml)。应用界面支持英语、简体中文、繁體中文和日本語，也可跟随系统。

参与讨论前可以查看[社区行为准则](CODE_OF_CONDUCT.md)。[无障碍说明](ACCESSIBILITY.md#finch-无障碍说明)列出了可用的替代操作和反馈方式；疑似安全问题请按[安全政策](SECURITY.md#报告安全问题)私下报告。
