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

以下按 3 分 41 秒的英文演示顺序整理。演示里的会议、审批和镜头使用示例数据。点击功能名称可跳到实际操作说明。

<p align="center"><img src="docs/assets/finch-tour.webp" alt="Finch 演示截图：25 分钟专注计时、同步歌词、Markdown 转 PDF 后的文件仓，以及 Codex 命令审批卡片" width="920" /></p>

| 演示时间 | 功能 | 可以做什么 |
| :--- | :--- | :--- |
| `00:03` | [Finch 工作台](#1-finch-工作台专注与系统状态) | 开始一轮专注，查看系统状态和下一场会议。 |
| `00:23` | [歌词](#2-歌词从预览播控到沉浸跟唱) | 在 Spotify 或 Apple Music 播放时看封面、控进度、跟唱。 |
| `00:41` | [日历](#3-日历查看日程与一键入会) | 预览会议、添加日程，通过活动链接直接加入。 |
| `00:57` | [文件仓](#4-文件仓暂存传输转换和剪贴板) | 拖入文件、转换 Markdown 为 PDF，搜索并置顶剪贴板。 |
| `01:27` | [AI 代理](#5-ai-代理查看进度与处理审批) | 查看本机代理进度，处理接入工具发来的审批。 |
| `01:46` | [小组件](#6-小组件待办随手记与快捷指令) | 勾选任务、记几行文字，或运行 Mac 快捷指令。 |
| `02:04` | [提词器](#7-提词器从导入文稿到开录) | 导入文稿，用倒计时、自动滚动或语音跟随读稿。 |
| `02:28` | [镜子](#8-镜子开会前查看镜头与补光) | 打开镜像预览，切换屏幕补光。 |
| `02:39` | [外观与设置](#外观与设置) | 配置虚拟灵动岛、材质、导航栏、手势和授权。 |

### 1. Finch 工作台：专注与系统状态

打开底部导航栏的 **Finch**，可以开始一轮专注、调整音量，也可以先看下一场会议还有多久。

- **番茄钟**：点击「专注」开始 25 分钟，点「休息」开始 5 分钟；也可拖动刻度选时长。支持暂停和重置，倒计时结束会提示。收起工作台后，仍可在灵动岛上查看计时状态。
- **三个音量滑块**：分别调整 Mac 系统输出、Spotify / Apple Music 播放器音量、系统提示音。播放器音量需要对应的桌面应用可用，并允许 Finch 进行自动化控制。
- **系统与日程速览**：查看 CPU、内存用量，或客户端上报的 AI 配额。迷你日历显示今天前后两天，点箭头可进入完整日历。有下一场会议时可查看倒计时；日程含会议链接时可直接加入。

### 2. 歌词：从预览播控到沉浸跟唱

在 **Spotify 或 Apple Music 桌面应用**里播放一首歌，鼠标移到灵动岛旁可以看曲目；点击进入「歌词」，就能查看封面与播放进度。

- **两种歌词布局**：沉浸模式把正在唱的一句放在中央，分栏模式将专辑封面、播放控制和歌词放在两侧。可以在歌词页切换，也可在「实时动态」设置默认布局。
- **播放控制**：上一首、播放 / 暂停、下一首和进度跳转。歌词有时间轴时，点击一句可跳到对应的播放位置。
- **媒体来源**：设置可自动选择播放器，也可指定 Spotify 或 Apple Music。首次控制播放器时，macOS 可能会询问自动化权限。歌词来自 [LRCLIB](https://lrclib.net/)，联网匹配后会在本机缓存；录音版本或歌词来源不同，歌词可能没有可用的时间轴。

### 3. 日历：查看日程与一键入会

- **从月历查到单日**：在「日历」里切换月份和日期，右侧查看当天日程及近期事件。点击「授权日历」后，Finch 会读取 macOS 日历里的近期事件。
- **从提醒进入会议**：当下一场会议临近时，可从灵动岛预览主题和时间。Finch 会检查日程的链接、地点和备注，识别 Google Meet、Zoom、Microsoft Teams、Webex、飞书和腾讯会议；有可识别的链接时，点「加入」交给浏览器或会议应用打开。提示可设置在会前 15–120 分钟显示。
- **快速新增**：选中日期，点「新建日程」，输入标题并保存。已授权时写入系统默认日历；未授权时保存在 Finch 本机。

### 4. 文件仓：暂存、传输、转换和剪贴板

比如把 `Notes.md` 拖到顶部，在「文件仓」点转换成 PDF，再把生成的文件拖进邮件或通过 AirDrop 发给别人。

- **多个文件口袋**：按项目新建、命名或切换口袋。可拖入文件，空口袋也可用「选择文件…」导入。文件仓记住原文件的位置；可以把文件拖出、在访达中显示，或从口袋移除。移除和清空口袋都不会删除源文件。
- **AirDrop**：可分享单个文件，也可将当前口袋里的文件一起发送。接收设备的选择由 macOS AirDrop 面板处理。
- **本地格式转换**：图片可输出为 PNG、JPG 或 PDF；UTF-8 的 TXT、Markdown 和代码文件可生成纯文本版 PDF；支持的视频可提取 M4A 音轨或按可用选项转为 MP4。转换不会覆盖原文件，结果保存在原文件旁，并加入同一个口袋。
- **剪贴板历史**：开启监听后，保留复制过的纯文本或访达文件记录。切到「剪贴板历史」可搜索、筛选、置顶和重新复制，也可删除单条记录或清空未置顶条目。可在设置中关闭监听。

### 5. AI 代理：查看进度与处理审批

终端里的 Codex 需要运行 `swift test` 时，接入 Finch 的客户端可以把请求显示到灵动岛。点开卡片看清命令和工作目录，再选择「批准」或「拒绝」，结果会返回给发出请求的工具。

- **自动发现运行中的工具**：可识别本机的 Antigravity、Claude / Claude Code、Codex、Cursor、Windsurf 和 Ollama。对于 Antigravity、Claude Code、Codex，Finch 还可读取可用的本地会话记录来补充动态。
- **会话、用量和审批分开处理**：无需接入就能看到已识别的本机进程。工具调用状态、审批请求、配额比例或重置时间等，则取决于接入方上报了哪些数据。
- **接入自己的工作流**：仓库提供 `finch-hook.sh`，可将本地终端脚本接到 Finch 的回环桥接服务。见[接入示例](#-ai-代理本地桥接)。

### 6. 小组件：待办、随手记与快捷指令

- **快捷待办**：输入任务，按回车或点击加号；做完后直接勾选。有 macOS 提醒事项权限时，可以把未完成任务导入 Finch。导入为单向操作，在 Finch 勾选不会修改系统提醒事项。
- **随手记**：在同一页写临时想法、会议要点或准备复制的文字，内容保存在本机。
- **快捷指令**：点击卡片运行 Mac 上已有的快捷指令。未找到可列出的快捷指令时，会显示 25 分钟专注、AirDrop、清空未置顶剪贴板等内置动作。

### 7. 提词器：从导入文稿到开录

- **准备文稿**：新建、切换、编辑或删除本机文稿，也可导入 `.txt`、`.md` 或剪贴板里的文本。
- **开始读稿**：支持开始、暂停、回到开头，以及调整字号和滚动速度。自动滚动可从开头先倒数 3 秒，方便开始录制。
- **语音跟随**：授权麦克风后，提词器根据讲话音量调整滚动，安静时放慢。这个功能不做语音识别、不录音，文稿也不会上传。可锁定提词器窗口，避免读稿时意外收起。

### 8. 镜子：开会前查看镜头与补光

进入「镜子」并授权摄像头后，可以查看左右翻转的实时预览。用屏幕上的补光环检查自己的状态，可选关闭、自然白、暖光或冷光。下一场会议有链接时，也能从这里直接加入。切到其他工作台或收起灵动岛后，Finch 会停止摄像头预览。

## 外观与设置

从 **Finch 菜单栏图标 → Finch 设置…**、灵动岛右键菜单或底部齿轮打开设置。

| 设置页 | 可以调整什么 |
| :--- | :--- |
| **通用** | 登录时启动、菜单栏图标、界面语言和全屏显示；调整刘海避让宽度、位置与虚拟灵动岛尺寸，也可开启演示模式预览示例内容。 |
| **Liquid** | 收起样式可选「一体融黑」「双岛伴生」「极简隐形」，材质可选 Liquid Glass、通透玻璃或原生纯黑；还能调整底部导航栏的大小、放大与自动隐藏，选择显示哪些入口。 |
| **手势** | 调整悬停延迟、选择悬停预览或直接展开，再按需启用下滑展开、上滑收起、横滑切页和触觉反馈。 |
| **实时动态** | 选择歌词布局、媒体来源和会议提示时间，也可试用示例审批、会议和文件提示。 |
| **Finch 工作台** | 选择和排序小组件，设置提词器倒计时、字号与镜子补光。 |
| **文件仓 / 拖放区** | 切换默认显示文件口袋或剪贴板历史，控制剪贴板监听、拖到顶部和摇晃唤出的行为，查看转换支持的类型。 |
| **AI 代理** | 查看本地桥接地址、已发现的工具与 Hook 示例，并按需显示进程、会话和用量详情。 |
| **授权** | 查看日历、提醒事项、摄像头、麦克风和自动化权限，也可从这里前往系统设置。 |
| **关于** | 查看 Finch 版本、当前显示器、刘海尺寸和输入硬件状态。 |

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
