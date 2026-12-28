<div align="center">

<img src="docs/assets/finch-readme-banner.png" alt="Finch for Mac — 原生灵动岛工作空间" width="100%" />

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">下载 macOS 27 主版</a></strong>
  · <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">下载 macOS 14 / 15 / 26 兼容版</a></strong>
  · <a href="https://github.com/joyayim/Finch/releases/tag/v1.0.1">发行说明</a>
</p>

<p>
  <img src="https://img.shields.io/badge/Platform-Apple%20Silicon-111827?style=flat-square&logo=apple" alt="Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.4" />
  <img src="https://img.shields.io/badge/Core%20data-Local-6366F1?style=flat-square" alt="Core data stays local" />
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-34D399?style=flat-square" alt="License MIT" />
  </a>
</p>

<p>
  <a href="#-下载与安装">下载与安装</a> ·
  <a href="#-核心模块">核心模块</a> ·
  <a href="#-外观与交互">外观与交互</a> ·
  <a href="#-ai-代理本地桥接">AI 代理桥接</a> ·
  <a href="#-权限与隐私">权限与隐私</a> ·
  <a href="#-源码构建与发布">源码构建</a> ·
  <a href="#-常见问题">常见问题</a>
</p>

</div>

Finch 是一款为 Mac 设计的原生灵动岛工作空间。音乐、日历、文件暂存、小组件和本机 AI 代理状态都能从菜单栏附近快速查看与操作。

---

## ✨ 为什么选择 Finch？

- **为灵动岛设计**：读取屏幕切口，将工作台展开在菜单栏下方。macOS 27 上会额外检测支持的多点触屏。
- **100% 真实本机数据**：无演示假数据，直接同步你的 Spotify / Apple Music 曲目与封面、macOS 系统日历与提醒事项、真实硬件音量/CPU/内存、本机快捷指令以及正在运行的 AI 编程工具。
- **极简原生架构**：纯 Swift 6.4 + SwiftUI + AppKit 打造，核心应用数据保存在本机，不需要账号。

---

## 📦 下载与安装

### 选择与你的 Mac 匹配的安装包

最新版 **Finch 1.0.1（Build 2）** 提供两个安装包。先打开 ** → 关于本机**，查看 macOS 版本和芯片。

| 你的系统 | 选择 v1.0.1 安装包 |
| :--- | :--- |
| **macOS 27 或更新** | [macOS 27 主版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)。最低要求 macOS 27；在支持的硬件上使用原生触屏检测。 |
| **macOS 26 Tahoe、15 Sequoia 或 14 Sonoma** | [macOS 14+ 兼容版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)。最低要求 macOS 14，使用鼠标或触控板操作；macOS 26.6.2 已实机验证启动，14 和 15 尚未实机验证。 |
| **macOS 13 或更早，或 Intel Mac** | 本次没有适用的安装包。 |

两个 DMG 均为 **Apple Silicon（arm64）**。打开选好的镜像，将 `Finch.app` 拖入 `Applications`（应用程序），然后在应用程序文件夹里打开 Finch。

> [!TIP]
> 如果提示「这个版本不能与此版本的 macOS 配合使用」，请回到上表确认安装包。macOS 26、15 和 14 需要兼容版。发行包采用临时签名（ad-hoc），未经 Apple 公证；如果提示「无法验证开发者」，请先确认下载来源并核对 [SHA-256](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)。

### 方式二：从源码一键编译（开发者）

**环境要求**：Apple Silicon Mac、Swift 6.4 和带 macOS 27 SDK 的 Xcode。兼容版也用该 SDK 编译触屏分支。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 运行测试
swift test

# 默认构建 macOS 27 主版
./Scripts/build_app.sh

# macOS 26、15、14 请改用：FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh
open build/Finch.app
```

---

## 🧩 核心模块

展开后通过底部悬浮胶囊导航栏在 8 大工作台间自由切换：

| 模块 | 核心能力 | 真实数据源 |
| :--- | :--- | :--- |
| **Finch 工作台** | 番茄钟滚轮计时、三条真实音量滑块（系统 / Spotify & Music / 提示音）、CPU 与内存实时曲线、迷你日历 | Mach 内核遥测 · AppleEvents · EventKit |
| **歌词（Lyrics）** | 沉浸式 5 行卡拉 OK 歌词与分栏播控切换，展示真实专辑封面与实时播放进度 | Spotify / Apple Music + [LRCLIB](https://lrclib.net/) 本地缓存 |
| **日历（Calendar）** | 月视图与当日日程列表，自动提取 Google Meet / Zoom / Teams / Webex / 飞书 / 腾讯会议链接一键入会 | macOS `EventKit`（跨月窗口）+ 本地持久化日程 |
| **文件仓（Tray）** | 多口袋暂存、拖拽/摇晃呼出、一键 **AirDrop**、本地格式转换（PNG/JPG/TXT/MD → PDF 等）、可搜索置顶剪贴板 | `NSPasteboard` · `NSSharingService` · 本地持久化 |
| **AI 代理（AI Agents）** | 自动发现本机运行的 AI 编程工具，支持在灵动岛直接 **批准 / 拒绝** 终端命令并查看配额 | 本机进程扫描（Antigravity / Claude / Codex / Cursor / Ollama）+ `127.0.0.1:27182` |
| **小组件（Widgets）** | 快捷待办（支持一键同步 macOS **提醒事项**）、随手记、直接运行本机 **快捷指令（Shortcuts）** | `EventKit` Reminders · `/usr/bin/shortcuts` · 本地持久化 |
| **提词器（Prompter）** | 多文稿管理、导入 `.txt/.md` 与剪贴板、3 秒倒计时、麦克风人声跟随滚动与锁屏防收起 | `AVAudioEngine` · 本地持久化 |
| **镜子（Mirror）** | 水平镜像前置摄像头预览 + 4 档 PROLED 补光环（关闭 / 自然白 / 暖光 / 冷光），离开即关闭镜头 | `AVCaptureSession` |

---

## 🎨 外观与交互

### 收起态形态与材质

| 维度 | 可选项 | 说明 |
| :--- | :--- | :--- |
| **收起态样式** | `一体融黑` / `双岛伴生` / `极简隐形` | 中央原生灵动岛区域点击穿透；左右双翼随实时状态切换（会议 / 文件 / 音乐封面 / AI 代理 / CPU） |
| **视觉材质** | `Liquid Glass` / `通透玻璃` / `原生纯黑` | 基于原生 `NSVisualEffectView (.behindWindow)` 渲染，质感通透且不遮挡菜单栏 |

### 触屏 + 键鼠双模交互

| 操作 | 触发效果 |
| :--- | :--- |
| **悬停左翼 / 右翼** | 在菜单栏下方弹出对应内容的轻量预览卡（Peek），跨翼移动自动切换 |
| **点击左翼 / 右翼** | 直接展开对应的完整工作台（日历 / 歌词 / 文件仓 / AI 代理 / Finch） |
| **点击预览卡 / 下拉** | 展开完整工作台；上滑、按 `Esc` 或点击外部区域自动收起 |
| **展开态左右横滑** | 在 8 个工作台之间流畅切换 |
| **拖文件到顶部 / 拖拽时轻摇鼠标** | 立即呼出文件仓接收区，松手收纳并支持 AirDrop 或格式转换 |

---

## 🤖 AI 代理本地桥接

Finch 在本机回环地址监听 `http://127.0.0.1:27182`（仅本机可访问），可零配置对接 Claude Code、OpenAI Codex 或任意终端脚本：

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

# 上报 Agent 会话状态
./Scripts/finch-hook.sh event "Claude Code" "main" "running_tool" "Running swift test..." 32000

# 阻塞等待用户在灵动岛点击「批准」或「拒绝」
./Scripts/finch-hook.sh approve "Claude Code" "Bash" "swift test" "$PWD"

# 上报真实配额进度（自动本地持久化）
./Scripts/finch-hook.sh usage "Claude Code" 0.35 0.22 "2h 后重置"
```

---

## 🔒 权限与隐私

Finch 无账号、无遥测，工作台与用户数据保存在本机：`~/Library/Application Support/Finch/`（歌词缓存位于 `~/Library/Caches/Finch/Lyrics/`）。为匹配歌词和专辑封面，Finch 会向 Apple iTunes 查询音乐元数据，并向 LRCLIB 查询歌词；这些查询需要网络连接。

| 系统权限 | 用途 | 启用时机 |
| :--- | :--- | :--- |
| **日历 / 提醒事项** | 读取真实会议日程与一键同步待办 | 仅在用户主动点击授权时请求 |
| **自动化（AppleEvents）** | 与 Spotify / Apple Music 同步曲目与调节音量 | 使用歌词或音量滑块时 |
| **摄像头** | 「镜子」页面实时水平镜像 | 仅停留「镜子」页期间开启，切走立即关闭 |
| **麦克风** | 提词器「语音跟随」本地实时计算音量起伏 | 仅开启语音跟随时启用，不录音、不落盘 |

---

## 🛠 源码构建与发布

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

权限清单位于 [`Packaging/Finch.entitlements`](Packaging/Finch.entitlements)，应用图标位于 [`Packaging/AppIcon.icns`](Packaging/AppIcon.icns)，构建脚本位于 [`Scripts/build_app.sh`](Scripts/build_app.sh) 与 [`Scripts/package_release_dmg.sh`](Scripts/package_release_dmg.sh)。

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

## 📄 开源协议与贡献

本项目基于 [MIT License](LICENSE) 开源，欢迎提 Issue、反馈建议或提交 Pull Request（详见 [CONTRIBUTING.md](CONTRIBUTING.md)）。
