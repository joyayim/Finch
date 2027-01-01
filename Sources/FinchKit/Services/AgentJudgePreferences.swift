import Foundation
import Security

@MainActor
enum AgentJudgePreferences {
    struct Settings: Sendable, Equatable {
        let baseURL: String
        let model: String
        let endpointAuthority: String
        let hasAPIKey: Bool
        let hasStoredAPIKey: Bool
        let insecureLocalEndpoint: Bool
        let isConfigured: Bool
    }

    private struct Credential: Codable {
        let endpoint: String
        let key: String
    }

    private static let endpointPreference = "agentJudge.baseURL"
    private static let modelPreference = "agentJudge.model"

    static func settings() -> Settings {
        let (baseURL, model) = preferenceValues()
        let endpoint = try? AgentJudgeClient.Endpoint(baseURL)
        let credential = try? loadCredential()
        let apiKey = endpoint.flatMap { matchingKey(for: $0, credential: credential) }
        return Settings(
            baseURL: endpoint?.baseURL.absoluteString ?? baseURL,
            model: model,
            endpointAuthority: endpoint.map { origin($0) } ?? "",
            hasAPIKey: apiKey != nil,
            hasStoredAPIKey: credential != nil,
            insecureLocalEndpoint: endpoint?.baseURL.scheme == "http",
            isConfigured: endpoint != nil && validModel(model) && (apiKey != nil || endpoint?.isLocal == true)
        )
    }

    /// An empty key leaves any Keychain item in place. Keys are only used for the URL they were saved with.
    static func save(baseURL: String, model: String, apiKey: String) throws {
        let endpoint = try AgentJudgeClient.Endpoint(baseURL)
        let model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard validModel(model) else { throw AgentJudgeClient.Error.invalidModel }
        let apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !apiKey.isEmpty {
            guard validKey(apiKey) else { throw AgentJudgeClient.Error.invalidAPIKey }
            try saveCredential(Credential(endpoint: endpoint.baseURL.absoluteString, key: apiKey))
        }
        UserDefaults.standard.set(endpoint.baseURL.absoluteString, forKey: endpointPreference)
        UserDefaults.standard.set(model, forKey: modelPreference)
    }

    static func removeAPIKey() throws {
        let status = SecItemDelete(keychainQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw AgentJudgeClient.Error.credentialStorage
        }
    }

    static func configuration(matching approved: Settings?) throws -> AgentJudgeClient.Configuration {
        let (baseURL, model) = preferenceValues()
        let endpoint = try AgentJudgeClient.Endpoint(baseURL)
        if let approved, endpoint.baseURL.absoluteString != approved.baseURL || model != approved.model {
            throw AgentJudgeClient.Error.settingsChanged
        }
        guard validModel(model) else { throw AgentJudgeClient.Error.invalidModel }
        let credential = try loadCredential()
        let apiKey = matchingKey(for: endpoint, credential: credential)
        guard apiKey != nil || endpoint.isLocal else { throw AgentJudgeClient.Error.missingAPIKey }
        return AgentJudgeClient.Configuration(endpoint: endpoint, model: model, apiKey: apiKey)
    }

    private static func preferenceValues() -> (baseURL: String, model: String) {
        let defaults = UserDefaults.standard
        let environment = ProcessInfo.processInfo.environment
        return (
            defaults.string(forKey: endpointPreference) ?? trimmed(environment["OPENAI_BASE_URL"]) ?? AgentJudgeClient.defaultBaseURL,
            defaults.string(forKey: modelPreference) ?? trimmed(environment["JUDGE_MODEL"]) ?? AgentJudgeClient.defaultModel
        )
    }

    private static func matchingKey(for endpoint: AgentJudgeClient.Endpoint, credential: Credential?) -> String? {
        if let credential, credential.endpoint == endpoint.baseURL.absoluteString, validKey(credential.key) {
            return credential.key
        }
        let environment = ProcessInfo.processInfo.environment
        guard let apiKey = trimmed(environment["OPENAI_API_KEY"]), validKey(apiKey),
              let environmentEndpoint = try? AgentJudgeClient.Endpoint(
                trimmed(environment["OPENAI_BASE_URL"]) ?? AgentJudgeClient.defaultBaseURL
              ),
              environmentEndpoint == endpoint else { return nil }
        return apiKey
    }

    private static func origin(_ endpoint: AgentJudgeClient.Endpoint) -> String {
        guard var components = URLComponents(url: endpoint.baseURL, resolvingAgainstBaseURL: false) else { return "" }
        components.path = ""
        return components.string ?? ""
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func validModel(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 256 && !value.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
    }

    private static func validKey(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 4_096 && value.utf8.allSatisfy { (33...126).contains($0) }
    }

    private static var keychainQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.finch.dynamicisland.agent-judge",
            kSecAttrAccount as String: "provider",
            kSecAttrSynchronizable as String: false,
        ]
    }

    private static func loadCredential() throws -> Credential? {
        var query = keychainQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data,
              let credential = try? JSONDecoder().decode(Credential.self, from: data) else {
            throw AgentJudgeClient.Error.credentialStorage
        }
        return credential
    }

    private static func saveCredential(_ credential: Credential) throws {
        let data = try JSONEncoder().encode(credential)
        let attributes = [kSecValueData as String: data]
        var status = SecItemUpdate(keychainQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var item = keychainQuery
            item[kSecValueData as String] = data
            item[kSecAttrLabel as String] = "Finch Agent Judge API Key"
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw AgentJudgeClient.Error.credentialStorage }
    }
}
