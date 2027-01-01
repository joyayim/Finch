import Foundation
import Security

@MainActor
enum LauncherAIPreferences {
    struct Settings: Equatable {
        let baseURL: String
        let model: String
        let hasAPIKey: Bool
        let hasStoredAPIKey: Bool
        let needsKeychainAccess: Bool
        let isConfigured: Bool
        let isAutomaticEnabled: Bool
    }

    enum Error: Swift.Error, Equatable {
        case credentialAccessRequired
        case credentialStorage
    }

    struct Credential: Codable {
        let endpoint: String
        let key: String
    }

    private static let baseURLPreference = "launcherAI.baseURL"
    private static let modelPreference = "launcherAI.model"
    private static let automaticPreference = "launcherAI.automaticEnabled"

    // A one-time authorization can be reused until Finch quits. Never cache a failure.
    private static var authorizedCredential: Credential?

    static var isAutomaticEnabled: Bool { UserDefaults.standard.bool(forKey: automaticPreference) }

    /// The visible destination for a local document review. It requires no keychain access.
    static func providerDestination() -> (endpoint: LauncherAIClient.Endpoint, model: String)? {
        let (baseURL, model) = preferenceValues()
        guard LauncherAIClient.isValidModel(model), let endpoint = try? LauncherAIClient.Endpoint(baseURL) else {
            return nil
        }
        return (endpoint, model)
    }

    static func settings() -> Settings {
        let (baseURL, model) = preferenceValues()
        let endpoint = try? LauncherAIClient.Endpoint(baseURL)
        let credential: Credential?
        let needsKeychainAccess: Bool
        do {
            credential = try loadCredential()
            needsKeychainAccess = false
        } catch {
            credential = nil
            needsKeychainAccess = (error as? Error) == .credentialAccessRequired
        }
        let key = endpoint.flatMap { matchingKey(for: $0, credential: credential) }
        let isConfigured = endpoint != nil && LauncherAIClient.isValidModel(model)
            && (key != nil || endpoint?.isLocal == true)
        return Settings(
            baseURL: baseURL,
            model: model,
            hasAPIKey: key != nil,
            hasStoredAPIKey: credential != nil || needsKeychainAccess,
            needsKeychainAccess: needsKeychainAccess,
            isConfigured: isConfigured,
            isAutomaticEnabled: isConfigured && isAutomaticEnabled
        )
    }

    /// A blank key keeps the existing credential, which still applies only to its saved URL.
    static func save(baseURL: String, model: String, apiKey: String) throws {
        let model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LauncherAIClient.isValidModel(model) else { throw LauncherAIClient.Error.invalidModel }
        let (endpoint, key) = try modelDiscoveryConfiguration(baseURL: baseURL, apiKey: apiKey)
        if !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let key {
            try saveCredential(Credential(endpoint: endpoint.baseURL.absoluteString, key: key))
        }

        let (previousBaseURL, previousModel) = preferenceValues()
        let defaults = UserDefaults.standard
        if previousBaseURL != endpoint.baseURL.absoluteString || previousModel != model {
            // Changing providers or models requires a fresh opt-in for automatic queries.
            defaults.removeObject(forKey: automaticPreference)
        }
        defaults.set(endpoint.baseURL.absoluteString, forKey: baseURLPreference)
        defaults.set(model, forKey: modelPreference)
    }

    static func setAutomaticEnabled(_ enabled: Bool) throws {
        if enabled { _ = try configuration() }
        UserDefaults.standard.set(enabled, forKey: automaticPreference)
    }

    static func resetSettings(in defaults: UserDefaults) {
        defaults.removeObject(forKey: baseURLPreference)
        defaults.removeObject(forKey: modelPreference)
        defaults.removeObject(forKey: automaticPreference)
    }

    /// Call only from the explicit reconnect button in settings.
    static func reconnectKeychain() throws {
        guard let credential = try readCredential(allowInteraction: true) else {
            throw LauncherAIClient.Error.missingAPIKey
        }
        authorizedCredential = credential
    }

    static func removeAPIKey() throws {
        let status = try withoutKeychainInteraction { SecItemDelete(keychainQuery as CFDictionary) }
        if status != errSecItemNotFound { try checkKeychainStatus(status) }
        authorizedCredential = nil
        UserDefaults.standard.removeObject(forKey: automaticPreference)
    }

    static func configuration() throws -> LauncherAIClient.Configuration {
        let (baseURL, model) = preferenceValues()
        return try configuration(baseURL: baseURL, model: model, credential: loadCredential())
    }

    static func configuration(
        baseURL: String, model: String, credential: @autoclosure () throws -> Credential?
    ) throws -> LauncherAIClient.Configuration {
        guard LauncherAIClient.isValidModel(model) else { throw LauncherAIClient.Error.invalidModel }
        let (endpoint, key) = try modelDiscoveryConfiguration(baseURL: baseURL, apiKey: "", credential: credential())
        return LauncherAIClient.Configuration(endpoint: endpoint, model: model, apiKey: key)
    }

    static func modelDiscoveryConfiguration(
        baseURL: String, apiKey: String
    ) throws -> (endpoint: LauncherAIClient.Endpoint, apiKey: String?) {
        try modelDiscoveryConfiguration(baseURL: baseURL, apiKey: apiKey, credential: loadCredential())
    }

    static func modelDiscoveryConfiguration(
        baseURL: String, apiKey: String, credential: @autoclosure () throws -> Credential?
    ) throws -> (endpoint: LauncherAIClient.Endpoint, apiKey: String?) {
        let endpoint = try LauncherAIClient.Endpoint(baseURL)
        let enteredKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !enteredKey.isEmpty {
            guard LauncherAIClient.isValidAPIKey(enteredKey) else { throw LauncherAIClient.Error.invalidAPIKey }
            return (endpoint, enteredKey)
        }
        let key: String?
        do {
            key = matchingKey(for: endpoint, credential: try credential())
        } catch Error.credentialAccessRequired where endpoint.isLocal {
            // Local servers can be used without a key even when Keychain is locked.
            key = nil
        }
        guard key != nil || endpoint.isLocal else { throw LauncherAIClient.Error.missingAPIKey }
        return (endpoint, key)
    }

    private static func preferenceValues() -> (baseURL: String, model: String) {
        let defaults = UserDefaults.standard
        return (
            defaults.string(forKey: baseURLPreference) ?? LauncherAIClient.defaultBaseURL,
            defaults.string(forKey: modelPreference) ?? ""
        )
    }

    private static func matchingKey(for endpoint: LauncherAIClient.Endpoint, credential: Credential?) -> String? {
        guard let credential, (try? LauncherAIClient.Endpoint(credential.endpoint)) == endpoint,
              LauncherAIClient.isValidAPIKey(credential.key) else { return nil }
        return credential.key
    }

    private static var keychainQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.finch.dynamicisland.launcher-ai",
            kSecAttrAccount as String: "provider",
            kSecAttrSynchronizable as String: false,
        ]
    }

    private static func loadCredential() throws -> Credential? {
        if let authorizedCredential { return authorizedCredential }
        return try readCredential(allowInteraction: false)
    }

    private static func readCredential(allowInteraction: Bool) throws -> Credential? {
        var query = keychainQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status: OSStatus
        if allowInteraction {
            status = SecItemCopyMatching(query as CFDictionary, &item)
        } else {
            status = try withoutKeychainInteraction { SecItemCopyMatching(query as CFDictionary, &item) }
        }
        if status == errSecItemNotFound { return nil }
        try checkKeychainStatus(status)
        guard let data = item as? Data,
              let credential = try? JSONDecoder().decode(Credential.self, from: data) else {
            throw Error.credentialStorage
        }
        return credential
    }

    private static func saveCredential(_ credential: Credential) throws {
        let data = try JSONEncoder().encode(credential)
        let status = try withoutKeychainInteraction {
            let status = SecItemUpdate(
                keychainQuery as CFDictionary,
                [kSecValueData as String: data] as CFDictionary
            )
            guard status == errSecItemNotFound else { return status }
            var item = keychainQuery
            item[kSecValueData as String] = data
            item[kSecAttrLabel as String] = "Finch Search & Launch AI API Key"
            return SecItemAdd(item as CFDictionary, nil)
        }
        try checkKeychainStatus(status)
        authorizedCredential = nil
    }

    private static func checkKeychainStatus(_ status: OSStatus) throws {
        switch status {
        case errSecSuccess: return
        case errSecInteractionNotAllowed, errSecAuthFailed, errSecUserCanceled:
            throw Error.credentialAccessRequired
        default: throw Error.credentialStorage
        }
    }

    // The existing item uses the macOS file-based Keychain. Per-query LocalAuthentication
    // contexts only suppress UI in the Data Protection Keychain. Restore this process setting
    // immediately; the main-actor operation is synchronous and never spans an await.
    private static func withoutKeychainInteraction<T>(_ operation: () -> T) throws -> T {
        var allowed = DarwinBoolean(false)
        try checkKeychainStatus(SecKeychainGetUserInteractionAllowed(&allowed))
        guard allowed.boolValue else { return operation() }
        try checkKeychainStatus(SecKeychainSetUserInteractionAllowed(false))
        defer { _ = SecKeychainSetUserInteractionAllowed(true) }
        return operation()
    }
}
