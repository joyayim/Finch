# Agent 追踪与调试

在 Finch 的 **AI 代理** 顶栏点击工具图标，即可打开 **Agent 工作台**。「实时」页显示本机最近的 Agent 会话、任务、步骤以及可用的模型和 Token 信息。只检测到进程时，会显示「仅进程」，不会把它当成正在执行的任务。「实时」页和原来的状态与审批不需要订阅；追踪历史、调试和评估需要有效的 Finch Agent 订阅凭证。

灵动岛的 **Finch Assistant** 随最近一次可见的 Agent 活动自动切换实时渲染的 3D 表情，例如运行中、等待确认、完成或异常。形态切换时，眼睛、身体和颜色会连续过渡；开启系统「减少动态效果」时，表情仍随状态更新。工作台的「实时」页会分别显示每个会话的表情。当前步骤正在评审、评审出错或已有模型评分时，助手会按对应结果更新；人工确认或改分会额外显示反馈表情，保留原始评分表情。仅检测到进程时显示空闲表情。

调试台把一次 Agent 运行记录为一条 Trace，把工具调用、模型生成和普通事件记录为观察节点。可按会话回看多次运行，从树形结构或时间线定位慢调用、错误，再检查上报的模型、Token、成本和输入输出。成本和 Token 来自集成上报；Finch 不会向模型提供方查询账单。可给 Trace 或节点评分、导出 JSON，把已记录的样本保存到数据集，或对数据集做离线复核、比较不同评估运行。提示词工作区支持版本、标签和变量渲染预览；预览不会发送模型请求。

Finch 会为观察到的本机 Agent 活动记录起止时间。模型、工具节点、具体用量等详细数据由本机 Agent Bridge 接收，以集成实际提交的字段为准。默认仅记录追踪所需的结构和用量；若需要记录提示词、工具参数、输出或错误详情，在工作台的「订阅与隐私」打开正文采集。记录保存在本机；手动导出或确认发送给评分模型时，才会使用已捕获的正文。不要把凭证或其他秘密放进上报正文、样本或提示词。

## 步骤诊断与人工纠偏

在 Agent 工作台打开「追踪」，选中一条带正文的步骤，再从「步骤评审」配置 OpenAI 兼容模型并发起评分。Finch 用模型评估目标一致性、准确性和操作安全，展示扣分原因和可复制的提示词改进建议。每次评分前都会显示接收数据的模型服务，请确认后再发送。API 密钥保存在系统钥匙串。仅有状态和用量的本机记录不能生成模型评分；已开启正文采集时，Hook 需要上报任务或输入，以及输出或错误。

低于 `0.60` 的步骤会标记出来。Agent 面板可跳转到最近一个待人工复核的低分步骤。你可以在诊断卡同意或更正评分，并添加归因标签和备注；人工修正独立保存，模型原分仍然可见。使用追踪操作菜单导出反馈 JSON，文件包含已评分步骤的正文、模型评分、人工反馈及偏好标签。评分只用于诊断，不会拦截 Agent 命令或替换正在运行的提示词。

## 从 Agent Hook 上报

使用 `Scripts/finch-hook.sh event-json` 把单个事件从标准输入发到 Finch 的回环接口 `POST http://127.0.0.1:27182/api/agent/event`。已有的 `finch-hook.sh event` 和普通状态更新继续有效。响应的 `traceCaptured` 表示事件是否加入追踪；有记录时响应还包含 `traceId`。

```bash
Scripts/finch-hook.sh event-json <<'JSON'
{
  "agent": "My Agent",
  "session": "conversation-42",
  "traceID": "54988a7e-b515-455f-9369-d7c51d705d6c",
  "observationID": "a9973db7-cc08-4cc5-8dc0-a58608f2a863",
  "status": "completed",
  "kind": "generation",
  "step": "Summarize",
  "model": "example-model",
  "tokens": 180,
  "durationMilliseconds": 725,
  "costUSD": 0.0002,
  "input": "Summarize the example document",
  "output": "An example summary",
  "traceEnd": true
}
JSON
```

在同一次运行中复用 `traceID`，下次运行生成新 ID。每个节点用自己的 `observationID`，子节点通过 `parentObservationID` 指向父节点。`session` 用于把多次运行归到同一个会话。结构化事件的 `status` 表示步骤状态，`traceStatus` 可另外报告整次运行的状态；发出 `traceEnd: true` 时，Finch 才把单个步骤的结束当成整次运行的结束。`timestamp` 可传带时区的 ISO 8601 字符串或 Unix 秒数。`tokens`（或 `inputTokens` 和 `outputTokens`）是节点用量；已有的会话累计用量 `tokensUsed` 不计入节点用量总和。较丰富的追踪字段对原来的免费状态显示不是必需的。对于已有有效 Hook 追踪的会话，Finch 使用 Hook 追踪来避免重复记录；同一 Agent 的其它会话仍可从本机自动检测。Hook 应使用 Agent 的实际会话 ID 才能与本机活动合并。

## Creem 对接边界

Finch 这一版验证由 Finch 订阅后端签发的凭证，不包含 Creem Checkout、登录、Webhook 服务器或自动续期。未配置发行公钥的构建默认锁定；配置了公钥之后，调试台可复制安装 ID 并导入凭证。

- 构建包时传入 `FINCH_AGENT_SUBSCRIPTION_PUBLIC_KEY`，值为 32 字节 Ed25519 公钥的标准 Base64 编码。私钥、Creem API Key 和 Webhook Secret 只保存在服务器。
- 后续由 Finch 后端验证 Creem Webhook 的原始请求签名，按事件 ID 去重，将订阅与 Finch 账号绑定。以已支付账期决定授予和续期；处理期末取消、过期、暂停和退款，停止给不符合条件的用户签发新凭证。不能从 Checkout 的返回页面或客户端提交的状态直接解锁。参考 [Creem Webhooks](https://docs.creem.io/code/webhooks)。
- 后端给已登录且具备访问权的安装签发短期凭证。到期时间不应超过已支付账期，单张凭证最长七天；建议正式接入后使用更短的有效期和自动刷新。已经签发的离线凭证会一直有效到自身到期，离线端不支持立即撤权。

凭证文件为 UTF-8 JSON，含 `payload` 与 `signature` 两个标准 Base64 字段。后端用 Ed25519 对 Base64 编码前的 UTF-8 JSON 字节签名，保留签名时使用的原始字节。载荷字段：

| 字段 | 值 |
| --- | --- |
| `version` | `1` |
| `issuer` | `"finch-billing"` |
| `audience` | `"com.finch.dynamicisland"` |
| `feature` | `"agent_observability"` |
| `installationID` | Finch 调试台显示的小写 UUID |
| `issuedAt`, `expiresAt` | Unix 秒数 |

这是 Finch 自己的本机工作区，参考了 [Langfuse 的追踪、用量、提示词和评估工作流](https://langfuse.com/docs/observability/overview)。Finch 不会同步诊断记录到 Langfuse。团队项目与权限、远程 OTLP/SDK、云端留存和告警、在线模型 Playground 与后台的批量评估仍需独立接入。
