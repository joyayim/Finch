# Contributing to Finch

感谢你对 **Finch** 的兴趣！欢迎通过 Issue 或 Pull Request 参与改进。

除非另有约定，新贡献适用项目的 [MIT + NO CLAUDE 许可证](LICENSE)。

- 普通问题用[问题反馈表](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml)，无障碍问题可查看[无障碍说明](ACCESSIBILITY.md)或[提交反馈](https://github.com/joyayim/Finch/issues/new?template=accessibility.yml)。
- 讨论和评审请遵循[社区行为准则](CODE_OF_CONDUCT.md)。疑似安全漏洞请按[安全政策](SECURITY.md#报告安全问题)私下报告。
- 提交 Pull Request 时，请在模板中写清改动原因、用户可见影响和验证结果；涉及兼容性时，注明实测的 macOS 版本和构建目标。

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
- 涉及应用代码的 PR，请运行与目标系统匹配的测试和构建，并注明未实测的系统。文档改动请检查链接和 GitHub 显示。
