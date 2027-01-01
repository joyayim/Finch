import AppKit
import SwiftUI

struct LauncherAISettingsView: View {
    let language: ResolvedLanguage

    @State private var saved: LauncherAIPreferences.Settings?
    @State private var baseURL = LauncherAIClient.defaultBaseURL
    @State private var model: String?
    @State private var models: [String] = []
    @State private var refreshTask: Task<Void, Never>?
    @State private var apiKey = ""
    @State private var passwordsAppURL: URL?
    @State private var errorMessage: String?

    private var matchesSavedEndpoint: Bool {
        guard let saved else { return false }
        return endpointIdentity(baseURL) == endpointIdentity(saved.baseURL)
    }

    private var hasChanges: Bool {
        guard let saved else { return false }
        return !matchesSavedEndpoint || (model ?? "") != saved.model || !trimmed(apiKey).isEmpty
    }

    private var hasSavedKey: Bool {
        saved?.hasAPIKey == true && matchesSavedEndpoint
    }

    private var canSave: Bool {
        hasChanges && !trimmed(baseURL).isEmpty && model != nil && refreshTask == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Copy.providerTitle(language))
                    .font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 8)
                configurationStatus
            }
            description(Copy.providerDescription(language))
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text(Copy.baseURL(language))
                    TextField(
                        LauncherAIClient.defaultBaseURL,
                        text: Binding(get: { baseURL }, set: updateBaseURL)
                    )
                    .accessibilityLabel(Copy.baseURL(language))
                    .frame(maxWidth: .infinity)
                }
                GridRow {
                    Text("API Key")
                    credentialControls
                }
                GridRow {
                    Text(Copy.model(language))
                    modelControls
                }
            }
            .font(.system(size: 12))
            .textFieldStyle(.roundedBorder)

            Label(Copy.keychainStorage(language), systemImage: "lock")
                .font(.caption)
                .foregroundStyle(.secondary)

            if saved?.needsKeychainAccess == true {
                HStack(spacing: 8) {
                    description(Copy.reconnectHint(language))
                    Spacer(minLength: 0)
                    Button(Copy.reconnectKeychain(language), action: reconnectKeychain)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if saved?.hasStoredAPIKey == true {
                    Button(Copy.removeKey(language), role: .destructive, action: removeKey)
                        .buttonStyle(.bordered)
                }
                Button(Copy.save(language), action: save)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
            .controlSize(.small)

            Divider()

            Toggle(
                Copy.automatic(language),
                isOn: Binding(
                    get: { saved?.isAutomaticEnabled == true },
                    set: setAutomatic
                )
            )
            .toggleStyle(.checkbox)
            .disabled(saved?.isAutomaticEnabled != true && (saved?.isConfigured != true || hasChanges))

            description(Copy.privacy(language))
        }
        .padding(12)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(Color.primary.opacity(0.09))
                .allowsHitTesting(false)
        }
        .onAppear {
            passwordsAppURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Passwords")
            reload()
        }
        .onDisappear {
            cancelRefresh()
            apiKey = ""
        }
    }

    private var configurationStatus: some View {
        let status: (title: String, symbol: String, tint: Color)
        if hasChanges {
            status = (Copy.unsaved(language), "circle.dashed", .orange)
        } else if saved?.isConfigured == true {
            status = (Copy.configured(language), "checkmark.circle.fill", .green)
        } else {
            status = (Copy.notConfigured(language), "circle", .secondary)
        }
        return Label {
            Text(status.title)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: status.symbol)
                .foregroundStyle(status.tint)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(status.tint.opacity(0.10), in: Capsule())
    }

    private var credentialControls: some View {
        HStack(spacing: 6) {
            // A saved credential is represented by a fixed prompt, never by the stored key.
            SecureField(
                "",
                text: Binding(get: { apiKey }, set: updateAPIKey),
                prompt: Text(verbatim: hasSavedKey ? "••••••••" : "")
            )
            .textContentType(.password)
            .accessibilityLabel("API Key")
            .accessibilityHint(hasSavedKey ? Copy.replaceKeyHint(language) : Copy.enterKeyHint(language))
            .frame(maxWidth: .infinity)
            .onSubmit {
                if canSave { save() }
            }

            if let passwordsAppURL {
                Button {
                    if !NSWorkspace.shared.open(passwordsAppURL) {
                        errorMessage = Copy.passwordsUnavailable(language)
                    }
                } label: {
                    Label(Copy.passwords(language), systemImage: "key")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(Copy.passwordsHelp(language))
                .accessibilityLabel(Copy.passwordsHelp(language))
            }
        }
    }

    private var modelControls: some View {
        HStack(spacing: 6) {
            Picker(Copy.model(language), selection: $model) {
                if model == nil {
                    Text(models.isEmpty ? Copy.refreshPrompt(language) : Copy.chooseModel(language))
                        .tag(nil as String?)
                }
                if models.isEmpty, let model {
                    Text(verbatim: model).tag(Optional(model))
                }
                ForEach(models, id: \.self) { id in
                    Text(verbatim: id).tag(Optional(id))
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .disabled(models.isEmpty || refreshTask != nil)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: refreshModels) {
                Group {
                    if refreshTask != nil {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .frame(width: 14, height: 14)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(trimmed(baseURL).isEmpty || refreshTask != nil)
            .help(Copy.refreshModels(language))
            .accessibilityLabel(refreshTask == nil ? Copy.refreshModels(language) : Copy.refreshingModels(language))
        }
    }

    private func description(_ value: String) -> some View {
        Text(value)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func endpointIdentity(_ value: String) -> String {
        (try? LauncherAIClient.Endpoint(value).baseURL.absoluteString) ?? trimmed(value)
    }

    private func updateBaseURL(_ value: String) {
        let changed = endpointIdentity(baseURL) != endpointIdentity(value)
        baseURL = value
        if changed {
            apiKey = ""
            resetModels()
        }
    }

    private func updateAPIKey(_ value: String) {
        let changed = trimmed(apiKey) != trimmed(value)
        apiKey = value
        if changed { resetModels() }
    }

    private func cancelRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func resetModels() {
        cancelRefresh()
        restoreSavedModel()
        errorMessage = nil
    }

    private func restoreSavedModel() {
        models = []
        if matchesSavedEndpoint, let saved, LauncherAIClient.isValidModel(saved.model) {
            model = saved.model
        } else {
            model = nil
        }
    }

    private func refreshModels() {
        guard refreshTask == nil else { return }
        errorMessage = nil
        do {
            let configuration = try LauncherAIPreferences.modelDiscoveryConfiguration(baseURL: baseURL, apiKey: apiKey)
            refreshTask = Task { @MainActor in
                defer { if !Task.isCancelled { refreshTask = nil } }
                do {
                    let available = try await LauncherAIClient.listModels(
                        endpoint: configuration.endpoint,
                        apiKey: configuration.apiKey
                    )
                    try Task.checkCancellation()
                    guard !available.isEmpty else {
                        restoreSavedModel()
                        errorMessage = Copy.emptyModels(language)
                        return
                    }
                    if model.map({ available.contains($0) }) != true {
                        model = nil
                    }
                    models = available
                } catch is CancellationError {
                    return
                } catch {
                    if !Task.isCancelled { errorMessage = message(for: error) }
                }
            }
        } catch {
            errorMessage = message(for: error)
        }
    }

    private func reload(preservingModels: Bool = false) {
        let values = LauncherAIPreferences.settings()
        saved = values
        baseURL = values.baseURL
        apiKey = ""
        if preservingModels {
            errorMessage = nil
        } else {
            resetModels()
        }
    }

    private func save() {
        guard let model else { return }
        do {
            try LauncherAIPreferences.save(baseURL: baseURL, model: model, apiKey: apiKey)
            reload(preservingModels: true)
        } catch {
            errorMessage = message(for: error)
        }
    }

    private func reconnectKeychain() {
        do {
            try LauncherAIPreferences.reconnectKeychain()
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
        saved = LauncherAIPreferences.settings()
    }

    private func removeKey() {
        do {
            try LauncherAIPreferences.removeAPIKey()
            saved = LauncherAIPreferences.settings()
            apiKey = ""
            resetModels()
        } catch {
            errorMessage = message(for: error)
        }
    }

    private func setAutomatic(_ value: Bool) {
        do {
            try LauncherAIPreferences.setAutomaticEnabled(value)
            saved = LauncherAIPreferences.settings()
            errorMessage = nil
        } catch {
            errorMessage = message(for: error)
        }
    }

    private func message(for error: Error) -> String {
        if error as? LauncherAIPreferences.Error == .credentialAccessRequired {
            return Copy.reconnectHint(language)
        }
        if error as? AgentJudgeClient.Error == .invalidEndpoint { return Copy.invalidEndpoint(language) }
        switch error as? LauncherAIClient.Error {
        case .invalidModel: return Copy.invalidModel(language)
        case .invalidAPIKey: return Copy.invalidKey(language)
        case .missingAPIKey: return Copy.missingKey(language)
        case .invalidResponse: return Copy.invalidModelsResponse(language)
        case .network: return Copy.unreachable(language)
        case .httpStatus(401), .httpStatus(403): return Copy.modelsDenied(language)
        case .httpStatus(404), .httpStatus(405), .httpStatus(501): return Copy.modelsUnsupported(language)
        case .httpStatus(429): return Copy.modelsRateLimited(language)
        case .httpStatus(let status): return "\(Copy.modelsFailed(language)) (HTTP \(status))"
        default: return Copy.keychainError(language)
        }
    }

    static let sectionTitle = LocalizedText(
        "搜索与启动 · AI 问答", "搜尋與啟動 · AI 問答", "Search & Launch AI", "検索と起動の AI"
    )

    private enum Copy {
        static let providerTitle = LocalizedText("AI 服务", "AI 服務", "AI provider", "AI サービス")
        static let providerDescription = LocalizedText(
            "连接 OpenAI 兼容服务，刷新列表后选择对话模型。",
            "連接 OpenAI 相容服務，重新整理清單後選擇對話模型。",
            "Connect an OpenAI-compatible provider, then refresh the list and choose a chat model.",
            "OpenAI 互換サービスに接続し、一覧を更新してチャットモデルを選びます。"
        )
        static let baseURL = LocalizedText("API 地址", "API 網址", "API URL", "API URL")
        static let model = LocalizedText("模型", "模型", "Model", "モデル")
        static let refreshPrompt = LocalizedText("刷新后选择模型", "重新整理後選擇模型", "Refresh to choose a model", "一覧を更新してモデルを選択")
        static let chooseModel = LocalizedText("选择对话模型", "選擇對話模型", "Choose a chat model", "チャットモデルを選択")
        static let refreshModels = LocalizedText("刷新模型列表", "重新整理模型清單", "Refresh model list", "モデル一覧を更新")
        static let refreshingModels = LocalizedText("正在获取模型", "正在取得模型", "Fetching models", "モデルを取得中")
        static let replaceKeyHint = LocalizedText("输入新 Key 即可替换", "輸入新 Key 即可取代", "Enter a new API key to replace the saved one", "新しい API キーを入力して保存済みのキーを置き換えます")
        static let enterKeyHint = LocalizedText("输入服务的 API Key", "輸入服務的 API Key", "Enter your provider’s API key", "サービスの API キーを入力")
        static let keychainStorage = LocalizedText("API Key 保存在本机钥匙串", "API Key 儲存在本機鑰匙圈", "API key is stored in this Mac’s Keychain", "API キーはこの Mac のキーチェーンに保存されます")
        static let passwords = LocalizedText("Apple 密码", "Apple 密碼", "Apple Passwords", "Apple パスワード")
        static let passwordsHelp = LocalizedText("打开 Apple「密码」", "打開 Apple「密碼」", "Open Apple Passwords", "Apple の「パスワード」を開く")
        static let passwordsUnavailable = LocalizedText("无法打开 Apple「密码」", "無法打開 Apple「密碼」", "Couldn’t open Apple Passwords", "Apple の「パスワード」を開けませんでした")
        static let save = LocalizedText("保存", "儲存", "Save", "保存")
        static let removeKey = LocalizedText("移除 API Key", "移除 API Key", "Remove API Key", "API キーを削除")
        static let configured = LocalizedText("已配置", "已設定", "Configured", "設定済み")
        static let notConfigured = LocalizedText("未配置", "未設定", "Not configured", "未設定")
        static let unsaved = LocalizedText("未保存", "未儲存", "Unsaved changes", "未保存")
        static let automatic = LocalizedText(
            "本机搜索无结果时自动问 AI",
            "本機搜尋無結果時自動詢問 AI",
            "Ask AI automatically when local search finds nothing",
            "ローカル検索で結果がないときに AI に自動で聞く"
        )
        static let privacy = LocalizedText(
            "AI 只会收到你提交的文字。开启自动问答后，「全部」中没有本机结果的非路径文字也会发送给服务商。Finch 不会附上文件或搜索结果。服务商可能收费。",
            "AI 只會收到你送出的文字。開啟自動問答後，「全部」中沒有本機結果的非路徑文字也會傳送給服務商。Finch 不會附上檔案或搜尋結果。服務商可能收費。",
            "AI receives the text you submit. With automatic answers on, unmatched non-path text in All is also sent to your provider. Finch does not attach files or search results. Provider charges may apply.",
            "AI に送るのは送信したテキストです。自動応答を有効にすると、「すべて」で一致する項目がないパス以外のテキストもサービスに送ります。ファイルや検索結果は添付されません。サービスの利用料がかかる場合があります。"
        )
        static let invalidEndpoint = LocalizedText(
            "请输入 HTTPS 地址；本机服务可用 http://127.0.0.1 或 http://[::1]。",
            "請輸入 HTTPS 網址；本機服務可用 http://127.0.0.1 或 http://[::1]。",
            "Use an HTTPS URL, or HTTP at 127.0.0.1 or [::1] for a local provider.",
            "HTTPS URL を使用してください。ローカルサービスでは 127.0.0.1 または [::1] に HTTP で接続できます。"
        )
        static let invalidModel = LocalizedText("请从列表中选择模型。", "請從清單中選擇模型。", "Choose a model from the list.", "一覧からモデルを選択してください。")
        static let invalidKey = LocalizedText("API Key 含有无效字符。", "API Key 含有無效字元。", "The API key contains invalid characters.", "API キーに無効な文字が含まれています。")
        static let missingKey = LocalizedText("请先填写此服务的 API Key。", "請先填寫此服務的 API Key。", "Enter an API key for this provider first.", "このサービスの API キーを先に入力してください。")
        static let reconnectKeychain = LocalizedText(
            "重新连接钥匙串", "重新連接鑰匙圈", "Reconnect Keychain", "キーチェーンに再接続"
        )
        static let reconnectHint = LocalizedText(
            "已保存的 API Key 需要授权。如系统提示，请选择「始终允许」。",
            "已儲存的 API Key 需要授權。如系統提示，請選擇「永遠允許」。",
            "The saved API key needs authorization. Choose Always Allow if macOS asks.",
            "保存済みの API キーには承認が必要です。macOS に求められたら「常に許可」を選択してください。"
        )
        static let keychainError = LocalizedText("Finch 无法访问钥匙串。", "Finch 無法存取鑰匙圈。", "Finch couldn’t access Keychain.", "Finch がキーチェーンにアクセスできませんでした。")
        static let emptyModels = LocalizedText(
            "服务商没有返回可选模型。请检查账号的模型权限或本机已安装的模型。",
            "服務商沒有傳回可選模型。請檢查帳號的模型權限或本機已安裝的模型。",
            "The provider returned no models. Check your account’s model access or the models installed on this Mac.",
            "サービスからモデルが返されませんでした。アカウントのモデル利用権限や、この Mac にインストール済みのモデルを確認してください。"
        )
        static let invalidModelsResponse = LocalizedText(
            "服务商没有返回可读取的模型列表，请检查填写的是兼容服务的 API 地址。",
            "服務商沒有傳回可讀取的模型清單，請確認填寫的是相容服務的 API 網址。",
            "The provider did not return a readable model list. Check that you entered a compatible API URL.",
            "モデル一覧を読み取れませんでした。互換サービスの API URL を入力したことを確認してください。"
        )
        static let unreachable = LocalizedText(
            "无法连接到服务商，请检查 API 地址和网络后重试。",
            "無法連線到服務商，請檢查 API 網址和網路後重試。",
            "Could not reach the provider. Check the API URL and your connection, then try again.",
            "サービスに接続できません。API URL とネットワークを確認してから再試行してください。"
        )
        static let modelsDenied = LocalizedText(
            "服务商拒绝了模型列表请求，请检查 API Key 和账号权限。",
            "服務商拒絕了模型清單請求，請檢查 API Key 和帳號權限。",
            "The provider denied the model list request. Check the API key and account permissions.",
            "サービスがモデル一覧のリクエストを拒否しました。API キーとアカウントの権限を確認してください。"
        )
        static let modelsUnsupported = LocalizedText(
            "未找到模型列表接口，请检查 API 地址，并确认服务商支持模型列表。",
            "找不到模型清單端點，請檢查 API 網址，並確認服務商支援模型清單。",
            "The model list endpoint was not found. Check the API URL and confirm that the provider supports model listing.",
            "モデル一覧のエンドポイントが見つかりません。API URL と、サービスがモデル一覧に対応しているかを確認してください。"
        )
        static let modelsRateLimited = LocalizedText(
            "服务商限制了请求频率，请稍后再刷新。",
            "服務商限制了請求頻率，請稍後重新整理。",
            "The provider is rate limiting requests. Try refreshing again shortly.",
            "サービスがリクエスト数を制限しています。しばらくしてから一覧を更新してください。"
        )
        static let modelsFailed = LocalizedText("获取模型列表失败", "無法取得模型清單", "Could not fetch models", "モデル一覧を取得できませんでした")
    }
}
