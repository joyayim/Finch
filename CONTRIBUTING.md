# Contributing to Finch

感谢你对 **Finch** 的兴趣！欢迎通过 Issue 或 Pull Request 参与改进。

## 本地开发与测试

请用带 macOS 27 SDK 的 Xcode 和 Swift 6.4。兼容版也使用同一工具链。

```bash
# 用 macOS 14 兼容目标运行测试
FINCH_DEPLOYMENT=macos14 swift test

# 构建并本地签名兼容版 build/Finch.app
FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh

# 启动验证
open build/Finch.app
```

打包两个发行版的命令见 [README](README.md#-源码构建与发布)。

## 开发规范
- 项目基于 **Swift 6.4** 严格并发检查构建，UI 状态与服务层统一使用 `@MainActor` 与 `@Observable`。
- 禁止在主线程执行同步 `Process`（如 `osascript`、`ps`、`shortcuts`）或阻塞网络请求，请使用 `Task.detached` 后回到 `MainActor` 更新状态。
- 新增或修改核心交互/几何逻辑时，请在 `Tests/FinchTests/FinchCoreTests.swift` 中补充对应测试用例。
- 提交 PR 前请确保 `swift test` 全部通过且 `./Scripts/build_app.sh` 构建成功。
