# Contributing to Finch

感谢你对 **Finch** 的兴趣！欢迎通过 Issue 或 Pull Request 参与改进。

## 本地开发与测试

```bash
# 运行全部单元与集成测试
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift test < /dev/null

# 构建并本地签名 build/Finch.app
./Scripts/build_app.sh

# 启动验证
open build/Finch.app
```

## 开发规范
- 项目基于 **Swift 6.4** 严格并发检查构建，UI 状态与服务层统一使用 `@MainActor` 与 `@Observable`。
- 禁止在主线程执行同步 `Process`（如 `osascript`、`ps`、`shortcuts`）或阻塞网络请求，请使用 `Task.detached` 后回到 `MainActor` 更新状态。
- 新增或修改核心交互/几何逻辑时，请在 `Tests/FinchTests/FinchCoreTests.swift` 中补充对应测试用例。
- 提交 PR 前请确保 `swift test` 全部通过且 `./Scripts/build_app.sh` 构建成功。
