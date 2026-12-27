<div align="center">

<img src="docs/assets/finch-icon.png" alt="Finch" width="112" height="112" />

<h1>Finch</h1>

<p><strong>触屏版 MacBook Pro 原生灵动岛工作空间</strong></p>

<p>
  实时同步歌词与真实专辑封面 · 系统日历一键入会 · 文件仓与剪贴板<br />
  本机 AI 编程代理监控与终端审批 · 100% 原生本地运行，轻触灵动岛即刻展开
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest">
    <img src="https://img.shields.io/badge/Download-Finch%20v1.0.0%20DMG-0EA5E9?style=for-the-badge&logo=apple&logoColor=white" alt="Download Finch v1.0.0 DMG" />
  </a>
</p>

<p>
  <img src="https://img.shields.io/badge/Platform-Apple%20Silicon%20%7C%20macOS%2027%2B-111827?style=flat-square&logo=apple" alt="Platform Apple Silicon macOS 27+" />
  <img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.4" />
  <img src="https://img.shields.io/badge/Data-100%25%20Local-6366F1?style=flat-square" alt="100% Local" />
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-34D399?style=flat-square" alt="License MIT" />
  </a>
</p>

<p>
  <a href="#-下载与安装">下载安装</a> ·
  <a href="#-核心模块">核心模块</a> ·
  <a href="#-外观与交互">外观与交互</a> ·
  <a href="#-ai-代理本地桥接">AI 代理桥接</a> ·
  <a href="#-权限与隐私">权限与隐私</a> ·
  <a href="#-源码构建与发布">源码构建</a> ·
  <a href="#-常见问题">常见问题</a>
</p>

</div>

---

## ✨ 为什么选择 Finch？

- **专为灵动岛而非刘海屏设计**：自动读取屏幕物理切口与多点触控能力，收起态精准避让并穿透系统原生灵动岛，展开态严格位于 45pt 菜单栏下方，**零遮挡菜单栏文字与状态图标**。
- **100% 真实本机数据**：无演示假数据，直接同步你的 Spotify / Apple Music 曲目与封面、macOS 系统日历与提醒事项、真实硬件音量/CPU/内存、本机快捷指令以及正在运行的 AI 编程工具。
- **极简原生架构**：纯 Swift 6.4 + SwiftUI + AppKit 打造，零 Electron 内存负担，所有个人数据仅保存在本机。

---

## 📦 下载与安装

### 方式一：直接下载 DMG（推荐）

1. 点击顶部按钮或前往 **[Releases 页面](https://github.com/joyayim/Finch/releases/latest)** 下载 `Finch-1.0.0.dmg`。
2. 双击打开镜像，将 **`Finch.app`** 拖入右侧 **`Applications`（应用程序）** 文件夹。
3. 在启动台或应用程序中打开 **Finch**。

> [!TIP]
> **首次打开若 macOS 提示「无法验证开发者」或「已损坏」？**
> 开源版本默认采用本地 ad-hoc 签名打包（未经过付费 Apple Developer 公证）。在终端执行一行命令解除隔离属性即可正常运行：
> ```bash
> xattr -cr /Applications/Finch.app
> ```
> 或前往 **系统设置 → 隐私与安全性**，在页面底部点击 **「仍要打开」**。

### 方式二：从源码一键编译（开发者）

**环境要求**：Apple Silicon Mac、macOS 27+、Swift 6.4 Command Line Tools。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 运行全部 14 项单元与集成测试
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift test < /dev/null

# 编译并打包带图标的 build/Finch.app
./Scripts/build_app.sh

# 启动应用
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

Finch **100% 本地运行，无账号、无遥测、无云端上传**。个人数据保存在 `~/Library/Application Support/Finch/`（歌词缓存位于 `~/Library/Caches/Finch/Lyrics/`）。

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
# 本地打包开源版 DMG（ad-hoc 签名）
APP_VERSION="1.0.0" ./Scripts/package_release_dmg.sh

# 使用 Apple Developer ID 证书 + Hardened Runtime 签名并自动提交公证
APP_VERSION="1.0.0" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

权限清单位于 [`Packaging/Finch.entitlements`](Packaging/Finch.entitlements)，应用图标位于 [`Packaging/AppIcon.icns`](Packaging/AppIcon.icns)，构建脚本位于 [`Scripts/build_app.sh`](Scripts/build_app.sh) 与 [`Scripts/package_release_dmg.sh`](Scripts/package_release_dmg.sh)。

</details>

---

## ❓ 常见问题

- **首次打开提示「已损坏」或「无法验证开发者」？**
  在终端运行 `xattr -cr /Applications/Finch.app` 清除 macOS 下载隔离标记后再打开。
- **日历里没有显示我的会议？**
  点击灵动岛「日历」页顶部的 **「授权日历」**（或在 **系统设置 → 隐私与安全性 → 日历** 勾选 Finch）。
- **歌词页没有同步到正在播放的歌？**
  目前支持原生 **Spotify** 与 **Apple Music**；若首次弹出自动化控制权限提示，请点击「允许」。
- **如何调整灵动岛避让宽度或位置？**
  点击菜单栏右上角 Finch 图标（或右键灵动岛）→ **Finch 设置…** 即可微调上边距、系统灵动岛避让宽度与悬停延迟。

---

## 📄 开源协议与贡献

本项目基于 [MIT License](LICENSE) 开源，欢迎提 Issue、反馈建议或提交 Pull Request（详见 [CONTRIBUTING.md](CONTRIBUTING.md)）。
