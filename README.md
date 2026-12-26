<div align="center">

<img src="docs/assets/finch-logo.svg" alt="Finch Logo" width="96" height="96" />

<h1>Finch</h1>

<p><strong>触屏版 MacBook Pro 原生灵动岛工作空间</strong></p>

<p>
  从实时同步歌词与专辑封面、系统日历一键入会、文件仓与剪贴板，<br />
  到本机 AI 编程代理监控与终端审批——100% 本地原生运行，轻触灵动岛即可展开你的桌面工作台。
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest">
    <img src="https://img.shields.io/badge/Release-v1.0.0-38BDF8?style=flat-square&logo=github" alt="Release v1.0.0" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Apple%20Silicon%20%7C%20macOS%2027%2B-111827?style=flat-square&logo=apple" alt="Platform Apple Silicon macOS 27+" />
  <img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.4" />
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

## 📦 下载与安装

### 方式一：直接下载 DMG 安装（推荐）

1. 前往 **[GitHub Releases](https://github.com/joyayim/Finch/releases/latest)** 下载最新版本的 `Finch-x.x.x.dmg`。
2. 双击打开 DMG，将 `Finch.app` 拖入右侧的 **`Applications`（应用程序）** 文件夹。
3. 在启动台或应用程序文件夹中打开 **Finch**。

> [!TIP]
> **首次打开若 macOS 提示「无法验证开发者」或「已损坏」？**
> 开源版本默认采用本地 ad-hoc 签名打包（暂未经过付费 Apple Developer 公证）。在终端执行一行命令解除隔离属性即可正常运行：
> ```bash
> xattr -cr /Applications/Finch.app
> ```
> 或者前往 **系统设置 → 隐私与安全性**，在页面底部点击 **「仍要打开」**。

### 方式二：从源码一键编译（开发者）

**环境要求**：Apple Silicon Mac、macOS 27+、Swift 6.4 Command Line Tools。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# 运行全部 14 项单元与集成测试
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift test < /dev/null

# 编译并打包 build/Finch.app
./Scripts/build_app.sh

# 启动应用
open build/Finch.app
```

---

## ✨ 核心模块

Finch 全部接入 **macOS 真实系统与本地数据**（无演示假数据），展开后通过底部悬浮胶囊导航栏在 8 大工作台间切换：

| 模块 | 核心能力 | 真实数据源 |
| :--- | :--- | :--- |
| **Nook 工作台** | 番茄钟滚轮计时、三条真实音量滑块（系统 / Spotify & Music / 提示音）、CPU 与内存实时曲线、迷你日历 | Mach 内核遥测 / AppleEvents / EventKit |
| **歌词（Lyrics）** | 沉浸式 5 行卡拉 OK 歌词与分栏播控切换，展示真实专辑封面与实时播放进度 | Spotify / Apple Music + [LRCLIB](https://lrclib.net/) 缓存 |
| **日历（Calendar）** | 月视图与当日日程列表，自动识别 Google Meet / Zoom / Teams / Webex / 飞书 / 腾讯会议并一键入会 | macOS `EventKit`（前后跨月窗口）+ 本地日程 |
| **文件仓（Tray）** | 多口袋文件暂存、拖拽/摇晃呼出、一键 **AirDrop**、本地格式转换（PNG/JPG/TXT/MD → PDF 等）、可搜索置顶剪贴板历史 | `NSPasteboard` + `NSSharingService` + 本地持久化 |
| **AI 代理（AI Agents）** | 自动发现本机运行的 AI 编程工具，支持在灵动岛上直接 **批准 / 拒绝** 终端工具调用并查看配额 | 本机进程扫描（Antigravity / Claude / Codex / Cursor / Ollama）+ `127.0.0.1:27182` HTTP 桥接 |
| **小组件（Widgets）** | 快捷待办（支持一键同步 macOS **提醒事项**）、随手记、直接调用本机 **快捷指令（Shortcuts）** | `EventKit` Reminders + `/usr/bin/shortcuts` + 本地持久化 |
| **提词器（Prompter）** | 多文稿管理、导入 `.txt/.md` 与剪贴板、3 秒准备倒计时、麦克风人声跟随滚动与锁屏防收起 | `AVAudioEngine` + 本地持久化 |
| **镜子（Mirror）** | 水平镜像前置摄像头预览 + 4 档 PROLED 补光环（关闭 / 自然白 / 暖光 / 冷光），离开该页立即关闭镜头 | `AVCaptureSession` |

---

## 🎨 外观与交互

### 收起态形态与材质

| 维度 | 可选项 | 说明 |
| :--- | :--- | :--- |
| **收起态样式** | `一体融黑` / `双岛伴生` / `极简隐形` | 自动避让中央原生系统灵动岛并保持点击穿透；左右双翼随实时活动动态切换（会议 / 文件 / 音乐 / AI 代理 / CPU） |
| **视觉材质** | `Liquid Glass` / `通透玻璃` / `原生纯黑` | 基于原生 `NSVisualEffectView (.behindWindow)` 渲染，展开态严格位于 45pt 菜单栏下方，零遮挡系统菜单栏 |

### 触屏 + 键鼠双模手势

| 操作 | 触发效果 |
| :--- | :--- |
| **悬停左翼 / 右翼** | 在菜单栏下方弹出对应内容的轻量预览卡（Peek），移动跨翼自动切换预览 |
| **点击左翼 / 右翼** | 直接展开对应的完整工作台（日历 / 歌词 / 文件仓 / AI 代理 / Nook） |
| **点击预览卡 / 下拉** | 展开完整工作台；向上轻扫或按 `Esc` / 点击外部区域自动收起 |
| **展开态左右横滑** | 在 8 个工作台标签页之间流畅切换 |
| **拖文件到顶部 / 拖拽时轻摇鼠标** | 立即呼出文件仓接收区，松手即收纳并支持 AirDrop 或格式转换 |

---

## 🤖 AI 代理本地桥接

Finch 启动时会在本机回环地址监听 `http://127.0.0.1:27182`（仅本机可访问），无需配置外网即可对接 Claude Code、OpenAI Codex 或任意终端脚本：

```mermaid
flowchart LR
    CLI["终端 AI 代理 / finch-hook.sh"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch AIAgentBridgeService"]
    Bridge -->|"实时状态 / 配额"| Island["灵动岛双翼 & AI 代理面板"]
    Bridge -->|"阻塞等待审批 (wait: true)"| Peek["灵动岛审批卡片（批准 / 拒绝）"]
    Peek -->|"返回 JSON 决策"| CLI
```

### 快速接入命令

```bash
# 1. 健康检查
./Scripts/finch-hook.sh health

# 2. 上报 Agent 会话状态
./Scripts/finch-hook.sh event "Claude Code" "main" "running_tool" "Running swift test..." 32000

# 3. 阻塞等待用户在灵动岛点击「批准」或「拒绝」
./Scripts/finch-hook.sh approve "Claude Code" "Bash" "swift test" "$PWD"

# 4. 上报真实配额进度（自动本地持久化）
./Scripts/finch-hook.sh usage "Claude Code" 0.35 0.22 "2h 后重置"
```

---

## 🔒 权限与隐私

Finch **100% 本地运行，无账号体系、无统计埋点、无云端上传**。所有用户数据均保存在本机 `~/Library/Application Support/Finch/`（同步歌词缓存位于 `~/Library/Caches/Finch/Lyrics/`）。

| 系统权限 | 用途 | 启用时机 |
| :--- | :--- | :--- |
| **日历 / 提醒事项** | 读取真实会议日程与一键同步待办 | 仅在用户主动点击授权时请求 |
| **自动化（AppleEvents）** | 与 Spotify / Apple Music 同步曲目、进度及调节系统音量 | 使用歌词或音量滑块时 |
| **摄像头** | 「镜子」页面实时水平镜像 | 仅停留「镜子」页期间开启，切走立即断电关闭 |
| **麦克风** | 提词器「语音跟随」本地实时计算音量起伏 | 仅开启语音跟随时启用，不录音、不落盘 |

---

## 🛠 源码构建与发布

<details>
<summary><strong>维护者打包与 Apple Developer ID 公证命令（点击展开）</strong></summary>

```bash
# 本地打包开源版 DMG（ad-hoc 签名）
APP_VERSION="1.0.0" ./Scripts/package_release_dmg.sh

# 使用 Apple Developer ID 证书 + Hardened Runtime 签名并自动提交公证
APP_VERSION="1.0.0" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

权限清单位于 [`Packaging/Finch.entitlements`](Packaging/Finch.entitlements)，打包脚本位于 [`Scripts/build_app.sh`](Scripts/build_app.sh) 与 [`Scripts/package_release_dmg.sh`](Scripts/package_release_dmg.sh)。

</details>

---

## ❓ 常见问题

- **为什么首次打开提示「已损坏」或「无法验证开发者」？**
  请执行 `xattr -cr /Applications/Finch.app` 清除 macOS 下载隔离标记后再打开。
- **日历里没有显示我的会议？**
  点击灵动岛「日历」页顶部的 **「授权日历」** 按钮（或前往 **系统设置 → 隐私与安全性 → 日历** 勾选 Finch）。
- **歌词页没有同步到正在播放的歌？**
  目前支持原生 **Spotify** 与 **Apple Music**；若首次弹出了自动化控制权限弹窗，请点击「允许」。
- **如何调整灵动岛避让宽度或上下位置？**
  点击菜单栏右上角 Finch 图标（或右键灵动岛）→ **Finch 设置…** 即可微调上边距、系统灵动岛避让宽度与悬停延迟。

---

## 📄 开源协议与贡献

本项目基于 [MIT License](LICENSE) 开源，欢迎提 Issue、反馈设计建议或提交 Pull Request（详见 [CONTRIBUTING.md](CONTRIBUTING.md)）。
