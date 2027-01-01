import Testing
@testable import FinchKit

@Suite("Launcher AI Preferences")
@MainActor
struct LauncherAIPreferencesTests {
    @Test("The key can be used only with the normalized URL for which it was saved")
    func bindsCredentialToProvider() throws {
        let credential = LauncherAIPreferences.Credential(endpoint: "https://ai.example/v1", key: "fixture-key")
        let configuration = try LauncherAIPreferences.configuration(
            baseURL: "https://AI.example:443/v1/",
            model: "small-model",
            credential: credential
        )
        #expect(configuration.apiKey == "fixture-key")

        for url in ["https://other.example/v1", "https://ai.example/other"] {
            #expect(throws: LauncherAIClient.Error.missingAPIKey) {
                try LauncherAIPreferences.configuration(baseURL: url, model: "small-model", credential: credential)
            }
        }
    }

    @Test("An unkeyed local provider never receives the saved remote key")
    func allowsLocalProviderWithoutKey() throws {
        let credential = LauncherAIPreferences.Credential(endpoint: "https://ai.example/v1", key: "fixture-key")
        let configuration = try LauncherAIPreferences.configuration(
            baseURL: "http://127.0.0.1:11434/v1",
            model: "local-model",
            credential: credential
        )
        #expect(configuration.endpoint.isLocal)
        #expect(configuration.apiKey == nil)
    }

    @Test("Refreshing models uses the entered key before consulting Keychain")
    func usesEnteredKeyForDiscovery() throws {
        func unavailableKeychain() throws -> LauncherAIPreferences.Credential? {
            throw LauncherAIPreferences.Error.credentialStorage
        }
        let configuration = try LauncherAIPreferences.modelDiscoveryConfiguration(
            baseURL: "https://ai.example/openai/v1",
            apiKey: " new-fixture-key\n",
            credential: unavailableKeychain()
        )
        #expect(configuration.apiKey == "new-fixture-key")
    }

    @Test("Refreshing models reuses a saved key only on the same normalized API base")
    func reusesSameProviderKeyForDiscovery() throws {
        let credential = LauncherAIPreferences.Credential(
            endpoint: "https://ai.example/team/v1/chat/completions",
            key: "fixture-key"
        )
        let configuration = try LauncherAIPreferences.modelDiscoveryConfiguration(
            baseURL: "https://ai.example/team/v1/models",
            apiKey: "",
            credential: credential
        )
        #expect(configuration.apiKey == "fixture-key")
        #expect(throws: LauncherAIClient.Error.missingAPIKey) {
            try LauncherAIPreferences.modelDiscoveryConfiguration(
                baseURL: "https://ai.example/other-team/v1",
                apiKey: "",
                credential: credential
            )
        }
    }

    @Test("A locked Keychain blocks cloud requests and leaves unkeyed local models usable")
    func distinguishesLockedKeychainFromMissingKey() throws {
        func lockedKeychain() throws -> LauncherAIPreferences.Credential? {
            throw LauncherAIPreferences.Error.credentialAccessRequired
        }

        #expect(throws: LauncherAIPreferences.Error.credentialAccessRequired) {
            try LauncherAIPreferences.configuration(
                baseURL: "https://ai.example/v1", model: "small-model", credential: lockedKeychain()
            )
        }
        let local = try LauncherAIPreferences.configuration(
            baseURL: "http://127.0.0.1:11434/v1", model: "local-model", credential: lockedKeychain()
        )
        #expect(local.apiKey == nil)
    }

    @Test("An unconfigured model is rejected before reading credentials")
    func checksModelFirst() {
        func lockedKeychain() throws -> LauncherAIPreferences.Credential? {
            throw LauncherAIPreferences.Error.credentialAccessRequired
        }

        #expect(throws: LauncherAIClient.Error.invalidModel) {
            try LauncherAIPreferences.configuration(
                baseURL: "https://ai.example/v1", model: "", credential: lockedKeychain()
            )
        }
    }
}
