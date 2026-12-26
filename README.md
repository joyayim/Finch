# Finch · macOS Dynamic Island Workspace

> 原生 macOS 触屏版 MacBook Pro 灵动岛工作空间（Swift 6.4 / SwiftUI / AppKit / Liquid Glass）。
> A native macOS Dynamic Island workspace featuring Liquid Glass, real-time synced lyrics, calendar meetings, file tray & AirDrop, clipboard history, AI coding agent approvals, teleprompter, and mirror.

![Swift 6.4](https://img.shields.io/badge/Swift-6.4-F05138?logo=swift&logoColor=white)
![Platform macOS](https://img.shields.io/badge/macOS-27%2B-000000?logo=apple&logoColor=white)
![License MIT](https://img.shields.io/badge/License-MIT-34D399)

---

## 核心功能

- **多形态悬浮胶囊与视觉材质**
  - 三种收起态：`双岛伴生`、`一体融黑`、`极简隐形`，自动识别屏幕物理切口并让中央系统原生灵动岛区域保持点击穿透。
  - 三种视觉材质：`Liquid Glass`、`通透玻璃`、`原生纯黑`。
  - 支持触屏点按、悬停分翼预览（Peek）、点击直达展开与悬浮底部胶囊导航栏。
- **实时音乐与逐行同步歌词（Lyrics）**
  - 自动同步 **Spotify** / **Apple Music** 当前曲目、实时播放进度与真实专辑封面。
  - 通过 [LRCLIB](https://lrclib.net/) 拉取真实 LRC 逐行同步歌词并本地缓存，支持沉浸歌词与分栏播控切换。
- **真实日历与会议一键入会（Calendar）**
  - 接入 macOS **EventKit** 同步真实日历日程（支持全天日程与月视图），自动提取 Google Meet / Zoom / Teams / Webex / 飞书会议 / 腾讯会议链接并一键入会。
- **文件仓、格式转换与剪贴板历史（Tray & Clipboard）**
  - 支持拖放文件至顶部灵动岛、轻摇鼠标呼出口袋、多口袋分类管理、一键 **AirDrop** 隔空投送、本地格式转换（PNG/JPG/TXT/MD → PDF 等）以及可搜索/置顶的持久化剪贴板历史。
- **AI 代理监控与终端审批桥接（AI Agents）**
  - 自动检测本机运行的 AI 编程工具进程（Antigravity / Claude Code / OpenAI Codex / Cursor / Windsurf / Ollama）。
  - 内置本地 HTTP 桥接服务 `http://127.0.0.1:27182`，支持终端 Agent 上报状态/配额，并在灵动岛直接 **批准 / 拒绝** 工具执行。
- **工作台与小组件（Nook & Widgets）**
  - 番茄钟滚轮计时器、真实系统音量 / Spotify & Music 播放器音量 / 系统提示音量三滑块、实时 CPU 与内存占用曲线。
  - 本地持久化待办（支持一键同步 macOS **提醒事项**）、随手记以及自动读取本机 **快捷指令（Shortcuts）**。
- **提词器与镜子（Prompter & Mirror）**
  - 持久化多文稿提词器（支持导入 `.txt/.md` 与剪贴板、3 秒倒计时、麦克风语音跟随滚动）。
  - 水平镜像前置摄像头预览 + PROLED 补光环，离开该页自动关闭镜头保护隐私。

---

## 下载与安装

### 方式一：直接下载 DMG（推荐）

1. 前往本仓库右侧的 **[Releases](../../releases)** 页面，下载最新版本的 `Finch-x.x.x.dmg`。
2. 双击打开 DMG，将 `Finch.app` 拖入 `Applications`（应用程序）文件夹。
3. 从启动台或应用程序文件夹打开 `Finch.app`。

> [!NOTE]
> **首次打开提示「无法验证开发者」或「已损坏」怎么办？**
> 开源版本默认使用本地 ad-hoc 签名发布（未经过付费 Apple Developer 公证）。如果 macOS Gatekeeper 拦截，只需在终端执行以下任一方法即可正常打开：
> ```bash
> xattr -cr /Applications/Finch.app
> ```
> 或前往 **系统设置 → 隐私与安全性**，在页面底部点击 **「仍要打开」**。

### 方式二：从源码编译（开发者）

**环境要求**：macOS 27+、Apple Silicon、Swift 6.4（Command Line Tools）。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 运行单元测试
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift test < /dev/null

# 编译并打包 build/Finch.app
./Scripts/build_app.sh

# 启动应用
open build/Finch.app
```

---

## 权限与隐私说明

Finch **100% 本地运行，无任何遥测、分析或云端账号同步**。所有个人数据（待办、随手记、文件口袋、剪贴板历史、提词文稿、AI 配额缓存）均保存在本机 `~/Library/Application Support/Finch/`。

各系统权限均按需请求：
- **日历 / 提醒事项**：用于在灵动岛展示真实日程、会议链接及同步待办。
- **自动化（AppleEvents）**：用于同步与控制 Spotify / Apple Music 播放状态及系统音量。
- **摄像头**：仅在打开「镜子」标签页时启用，切走或收起立即关闭。
- **麦克风**：仅在提词器开启「语音跟随」时本地计算音量起伏，不录音、不上传。

---

## AI 代理本地 Hook 接入

```bash
# 健康检查
./Scripts/finch-hook.sh health

# 上报 Agent 会话状态
./Scripts/finch-hook.sh event "Claude Code" "my-session" "running_tool" "Running tests..." 32000

# 阻塞等待用户在灵动岛点击「批准」或「拒绝」
./Scripts/finch-hook.sh approve "Claude Code" "Bash" "swift test" "$PWD"

# 上报真实配额进度
./Scripts/finch-hook.sh usage "Claude Code" 0.35 0.22 "2h 后重置"
```

---

## 打包发布 DMG（维护者）

```bash
# 本地打包开源版 DMG（ad-hoc 签名）
APP_VERSION="1.0.0" ./Scripts/package_release_dmg.sh

# 使用 Apple Developer ID 签名并自动提交公证（Notarization）
APP_VERSION="1.0.0" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

---

## 开源协议

本项目基于 [MIT License](LICENSE) 开源，欢迎自由使用、修改与提交 PR（详见 [CONTRIBUTING.md](CONTRIBUTING.md)）。
