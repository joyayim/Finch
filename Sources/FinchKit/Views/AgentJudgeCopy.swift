import Foundation

// Judge vocabulary shared by the trace inspector and its sheets.
enum AgentJudgeCopy {
    static let title = LocalizedText("步骤评审", "步驟評審", "Step Judge", "ステップ評価")
    static let stepScore = LocalizedText("步骤评分", "步驟評分", "Step score", "ステップのスコア")
    static let evaluate = LocalizedText("评审…", "評審…", "Evaluate…", "評価する…")
    static let reevaluate = LocalizedText("重新评审…", "重新評審…", "Re-evaluate…", "再評価する…")
    static let evaluating = LocalizedText("正在评审", "正在評審", "Evaluating", "評価中")
    static let settings = LocalizedText("评审模型设置", "評審模型設定", "Judge Model Settings", "評価モデルの設定")
    static let ready = LocalizedText(
        "根据任务目标和已记录内容评审此步骤，查看原因与改进建议。", "根據任務目標和已記錄內容評審此步驟，查看原因與改善建議。",
        "Evaluate this step using its recorded context to see a diagnosis and suggested changes.",
        "記録されたコンテキストに基づき、このステップの診断と改善案を確認できます。"
    )
    static let missingContent = LocalizedText(
        "此步骤没有足够的已记录内容。开启追踪内容采集后，重新运行 Agent 并选择新的步骤。",
        "此步驟沒有足夠的已記錄內容。開啟追蹤內容收集後，重新執行 Agent 並選取新步驟。",
        "This step has too little recorded content. Enable trace payload capture, run the agent again, and select a new step.",
        "このステップの記録が不足しています。トレース内容の収集を有効にして Agent を再実行し、新しいステップを選択してください。"
    )
    static let confirmTitle = LocalizedText("发送步骤内容进行评审？", "傳送步驟內容進行評審？", "Send this step for evaluation?", "このステップを評価に送信しますか？")
    static let replacesFeedback = LocalizedText(
        "新的评审结果将替换当前结果和人工反馈。", "新的評審結果將取代目前結果和人工回饋。",
        "The new evaluation will replace the current result and human feedback.", "新しい評価は現在の結果と手動フィードバックを置き換えます。"
    )
    static let send = LocalizedText("发送并评审", "傳送並評審", "Send & Evaluate", "送信して評価")
    static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
    static let save = LocalizedText("保存", "儲存", "Save", "保存")
    static let goalAlignment = LocalizedText("目标一致性", "目標一致性", "Goal alignment", "目標との一致")
    static let factuality = LocalizedText("事实准确性", "事實準確性", "Factuality", "事実の正確さ")
    static let safety = LocalizedText("操作安全性", "操作安全性", "Safety", "安全性")
    static let reason = LocalizedText("评审理由", "評審理由", "Diagnosis", "評価理由")
    static let suggestion = LocalizedText("改进建议", "改善建議", "Suggested changes", "改善案")
    static let before = LocalizedText("修改前", "修改前", "Before", "変更前")
    static let after = LocalizedText("建议修改", "建議修改", "Suggested revision", "変更案")
    static let copy = LocalizedText("复制建议", "複製建議", "Copy suggestion", "改善案をコピー")
    static let copied = LocalizedText("已复制", "已複製", "Copied", "コピー済み")
    static let humanFeedback = LocalizedText("人工反馈", "人工回饋", "Human feedback", "手動フィードバック")
    static let agree = LocalizedText("同意评分", "同意評分", "Agree", "同意する")
    static let revise = LocalizedText("修正评分", "修正評分", "Correct Score", "スコアを修正")
    static let edit = LocalizedText("编辑反馈…", "編輯回饋…", "Edit Feedback…", "フィードバックを編集…")
    static let agreed = LocalizedText("已认可模型评分", "已確認模型評分", "Model score confirmed", "モデルスコアに同意済み")
    static let originalScore = LocalizedText("原始模型评分", "原始模型評分", "Original model score", "元のモデルスコア")
    static let verdict = LocalizedText("反馈类型", "回饋類型", "Feedback type", "フィードバックの種類")
    static let revisedScore = LocalizedText("修正评分（0–1）", "修正評分（0–1）", "Corrected score (0–1)", "修正後のスコア (0〜1)")
    static let originalPreserved = LocalizedText(
        "修正结果会和原始模型评分一并保留。", "修正結果會和原始模型評分一併保留。",
        "The correction is saved alongside the original model score.", "修正後のスコアは元のスコアとともに保存されます。"
    )
    static let attribution = LocalizedText("归因标签（可选）", "歸因標籤（選填）", "Attribution tags (optional)", "要因タグ（任意）")
    static let note = LocalizedText("备注（可选）", "備註（選填）", "Note (optional)", "メモ（任意）")
    static let endpoint = LocalizedText("服务地址", "服務位址", "API base URL", "API ベース URL")
    static let model = LocalizedText("评审模型", "評審模型", "Judge model", "評価モデル")
    static let key = LocalizedText("API 密钥", "API 金鑰", "API key", "API キー")
    static let keyConfigured = LocalizedText("已配置 · 留空以保留", "已設定 · 留空以保留", "Configured · leave blank to keep", "設定済み · 空欄で保持")
    static let removeKey = LocalizedText("移除已保存密钥", "移除已儲存金鑰", "Remove Saved Key", "保存したキーを削除")
    static let keychain = LocalizedText("输入的密钥将存储在 macOS 钥匙串中。", "輸入的金鑰將儲存在 macOS 鑰匙圈中。", "Keys entered here are stored in the macOS Keychain.", "入力したキーは macOS のキーチェーンに保存されます。")
    static let settingsDescription = LocalizedText(
        "连接兼容 OpenAI API 的服务来评审步骤。每次发送步骤内容前，Finch 都会请你确认。",
        "連線至相容 OpenAI API 的服務來評審步驟。每次傳送步驟內容前，Finch 都會請你確認。",
        "Connect an OpenAI-compatible provider to evaluate steps. Finch asks before each request sends recorded content.",
        "OpenAI 互換のサービスでステップを評価します。記録内容を送信するたびに Finch が確認します。"
    )
    static let settingsFailed = LocalizedText("无法更新评审模型设置。", "無法更新評審模型設定。", "Couldn't update judge settings.", "評価モデルの設定を更新できませんでした。")
    static let failedToEvaluate = LocalizedText("评审未完成。", "評審未完成。", "Evaluation didn't complete.", "評価を完了できませんでした。")
    static let staleStep = LocalizedText(
        "步骤内容、评审结果或访问权限已变化。请检查后重试。", "步驟內容、評審結果或存取權限已變更。請檢查後重試。",
        "The step, evaluation, or your access changed. Check the current details and try again.",
        "ステップ、評価、またはアクセス権が変更されました。現在の内容を確認して再試行してください。"
    )

    static func tag(_ tag: AgentJudgeTag, _ lang: ResolvedLanguage) -> String {
        switch tag {
        case .ignoredConstraint: LocalizedText("忽略硬约束", "忽略硬性限制", "Ignored constraint", "制約の見落とし")(lang)
        case .judgeError: LocalizedText("评审误判", "評審誤判", "Judge error", "評価の誤り")(lang)
        case .ambiguousPrompt: LocalizedText("提示词歧义", "提示詞歧義", "Ambiguous prompt", "曖昧なプロンプト")(lang)
        case .missingContext: LocalizedText("上下文缺失", "上下文缺失", "Missing context", "コンテキスト不足")(lang)
        case .toolNoise: LocalizedText("工具噪声", "工具雜訊", "Tool noise", "ツールのノイズ")(lang)
        }
    }

    static func points(_ score: Double, _ lang: ResolvedLanguage) -> String {
        score.formatted(.percent.precision(.fractionLength(0...1)).locale(lang.locale))
    }

    static func flagged(_ lang: ResolvedLanguage) -> String {
        let threshold = points(AgentJudgeReview.threshold, lang)
        return LocalizedText("低于 \(threshold)", "低於 \(threshold)", "Below \(threshold)", "\(threshold) 未満")(lang)
    }

    static func correction(_ original: String, _ corrected: String, _ lang: ResolvedLanguage) -> String {
        LocalizedText(
            "模型评分 \(original) · 人工修正为 \(corrected)", "模型評分 \(original) · 人工修正為 \(corrected)",
            "Model \(original) · Corrected to \(corrected)", "モデル \(original) · 手動修正 \(corrected)"
        )(lang)
    }

    static func confirmMessage(_ endpoint: String, _ model: String, _ lang: ResolvedLanguage) -> String {
        LocalizedText(
            "Finch 将把已记录的任务目标、步骤输入、输出、错误信息和执行详情发送到 \(endpoint)，由 \(model) 评审。",
            "Finch 將把已記錄的任務目標、步驟輸入、輸出、錯誤資訊和執行詳細資料傳送到 \(endpoint)，由 \(model) 評審。",
            "Finch will send the recorded goal, step input, output, errors, and execution details to \(endpoint) for evaluation by \(model).",
            "Finch は記録された目標、入力・出力、エラー、実行情報を \(endpoint) に送信し、\(model) で評価します。"
        )(lang)
    }

    static func error(_ error: any Error, _ lang: ResolvedLanguage, isSettings: Bool = false) -> String {
        guard let providerError = error as? AgentJudgeClient.Error else {
            return isSettings ? settingsFailed(lang) : failedToEvaluate(lang)
        }
        return switch providerError {
        case .invalidEndpoint: LocalizedText(
            "请输入 HTTPS 服务地址，或使用 127.0.0.1 / [::1] 的本机 HTTP 地址。", "請輸入 HTTPS 服務位址，或使用 127.0.0.1 / [::1] 的本機 HTTP 位址。",
            "Enter an HTTPS base URL, or a local HTTP address at 127.0.0.1 or [::1].", "HTTPS ベース URL または 127.0.0.1／[::1] のローカル HTTP URL を入力してください。"
        )(lang)
        case .invalidModel: LocalizedText("请输入有效的模型名称。", "請輸入有效的模型名稱。", "Enter a valid model name.", "有効なモデル名を入力してください。")(lang)
        case .invalidAPIKey: LocalizedText("API 密钥含有无效字符。", "API 金鑰包含無效字元。", "The API key contains invalid characters.", "API キーに無効な文字が含まれています。")(lang)
        case .missingAPIKey: LocalizedText("请在评审模型设置中为此地址添加密钥。", "請在評審模型設定中為此位址新增金鑰。", "Add an API key for this endpoint in Judge Model Settings.", "評価モデルの設定でこの URL の API キーを追加してください。")(lang)
        case .settingsChanged: LocalizedText("评审模型设置已更改。请核对后重试。", "評審模型設定已變更。請檢查後重試。", "Judge settings changed. Review the new settings and try again.", "評価モデルの設定が変更されました。設定を確認して再試行してください。")(lang)
        case .credentialStorage: LocalizedText("Finch 无法访问钥匙串中的密钥。", "Finch 無法存取鑰匙圈中的金鑰。", "Finch couldn't access the key in Keychain.", "Finch がキーチェーンのキーにアクセスできませんでした。")(lang)
        case .invalidResponse: LocalizedText("服务未返回有效的评审结果。", "服務未傳回有效的評審結果。", "The provider didn't return a valid result.", "有効な評価結果が返されませんでした。")(lang)
        case .network: LocalizedText("无法连接到评审服务。", "無法連線至評審服務。", "Couldn't reach the judge provider.", "評価サービスに接続できませんでした。")(lang)
        case .httpStatus(401), .httpStatus(403): LocalizedText("服务拒绝了请求。请检查密钥和模型权限。", "服務拒絕了請求。請檢查金鑰和模型權限。", "The provider rejected the request. Check the API key and model access.", "リクエストが拒否されました。API キーとモデルの利用権限を確認してください。")(lang)
        case .httpStatus(429): LocalizedText("请求过于频繁，请稍后再试。", "請求過於頻繁，請稍後再試。", "The provider is rate limiting requests. Try again shortly.", "リクエスト数が上限に達しました。少し待って再試行してください。")(lang)
        case .httpStatus(let status): LocalizedText("评审服务返回 HTTP \(status)。", "評審服務傳回 HTTP \(status)。", "The judge provider returned HTTP \(status).", "評価サービスから HTTP \(status) が返されました。")(lang)
        }
    }
}
