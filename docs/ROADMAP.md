# Finch roadmap

[中文路线图](#中文路线图) · [Project home](../README.md) · [Changelog](../CHANGELOG.md) · [Suggest a feature](https://github.com/joyayim/Finch/issues/new?template=feature_request.yml)

These are proposed priorities for Finch. Feedback and testing will shape the scope and order; there are no promised versions or dates.

| Stage | Area | What to investigate or improve |
| --- | --- | --- |
| Verify next | macOS compatibility | Run the compatibility build on physical Macs with macOS 14 and 15; test the main build on macOS 27 and test native touch where supported. Record what was tested in the release notes. |
| Verify next | First launch and permissions | Check the download, install, and upgrade flows on each supported system. Make it easier to recover after a permission request is declined. |
| Planned investigation | Distribution | Evaluate Developer ID signing and Apple notarization so a future release can reduce first-launch friction. |
| Planned investigation | Island layout and input | Check the workspace on different display sizes, notch and external display layouts, and with keyboard and trackpad input. |
| Open for feedback | Language and accessibility | Use community feedback to prioritize documentation translations, app-localization gaps, keyboard navigation, and VoiceOver. |

To [report a compatibility problem](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml), include your macOS version, Mac model or chip, the build you tried, and which step worked or failed. For a [feature idea](https://github.com/joyayim/Finch/issues/new?template=feature_request.yml), describe what you are trying to do and where the current workflow gets in the way.

## 中文路线图

[English](#finch-roadmap) · [项目主页](../README.md) · [更新日志](../CHANGELOG.md#中文更新日志)

以下是计划验证和探索的方向。优先顺序会根据测试和反馈调整，没有承诺的版本号或日期。

| 阶段 | 方向 | 计划验证或改进 |
| --- | --- | --- |
| 优先验证 | macOS 兼容性 | 在 macOS 14、15 实机运行兼容版，在 macOS 27 实机运行主版，并在支持的硬件上验证触屏；将测试范围写入发行说明。 |
| 优先验证 | 首次启动与权限 | 检查各系统上的下载、安装和升级流程，让拒绝过的权限更容易恢复。 |
| 计划探索 | 安装包分发 | 评估 Developer ID 签名和 Apple 公证，减少首次打开的阻碍。 |
| 计划探索 | 灵动岛布局与操作 | 验证不同尺寸、带刘海屏或外接屏幕上的布局，以及键盘和触控板操作。 |
| 欢迎反馈 | 语言与辅助功能 | 按用户反馈改进文档翻译、应用内翻译、键盘导航和 VoiceOver。 |

[报告兼容性问题](https://github.com/joyayim/Finch/issues/new?template=bug_report.yml)时，请附上 macOS 版本、Mac 型号或芯片、安装包，以及在哪一步遇到问题。[提出功能建议](https://github.com/joyayim/Finch/issues/new?template=feature_request.yml)时，欢迎说明你想完成什么，以及当前操作哪里不便。
