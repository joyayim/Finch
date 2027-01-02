import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher AI")
struct LauncherAIClientTests {
    @Test("Full launcher endpoint URLs resolve to the same API root as the model catalog")
    func normalizesPastedEndpoints() throws {
        let base = try LauncherAIClient.Endpoint("https://provider.example/team%20space/api/v1")
        for path in ["/team%20space/api/v1/chat/completions/", "/team%20space/api/v1/models"] {
            let pasted = try LauncherAIClient.Endpoint(" https://PROVIDER.example:443\(path) ")
            #expect(pasted == base)
            #expect(pasted.completionURL.absoluteString == "https://provider.example/team%20space/api/v1/chat/completions")
            #expect(pasted.modelsURL.absoluteString == "https://provider.example/team%20space/api/v1/models")
        }
        #expect(try LauncherAIClient.Endpoint("https://api.openai.com/").baseURL.absoluteString == "https://api.openai.com/v1")
        #expect(try LauncherAIClient.Endpoint("https://provider.example/").modelsURL.absoluteString == "https://provider.example/models")
        #expect(try LauncherAIClient.Endpoint("https://provider.example/models/team").baseURL.absoluteString == "https://provider.example/models/team")
        #expect(try LauncherAIClient.Endpoint(base.baseURL.absoluteString) == base)
        #expect(throws: AgentJudgeClient.Error.invalidEndpoint) {
            try LauncherAIClient.Endpoint("https://provider.example/team/v1/chat/completions/models")
        }
    }

    @Test("A question uses the configured provider, sends no local search data, and reads its reply")
    func asksConfiguredProvider() async throws {
        let configuration = LauncherAIClient.Configuration(
            endpoint: try .init("https://PROVIDER.example:443/api/v1/"),
            model: "example-small",
            apiKey: "test-example-key"
        )

        let answer = try await LauncherAIClient.answer(" 为什么海水是咸的？ ", configuration: configuration) { request in
            #expect(request.url?.absoluteString == "https://provider.example/api/v1/chat/completions")
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-example-key")
            #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
            let body = try #require(request.httpBody)
            let payload = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(Set(payload.keys) == ["model", "messages"])
            #expect(payload["model"] as? String == "example-small")
            let messages = try #require(payload["messages"] as? [[String: String]])
            #expect(messages.map { $0["role"] } == ["system", "user"])
            #expect(messages.last == ["role": "user", "content": "为什么海水是咸的？"])
            #expect(!String(decoding: body, as: UTF8.self).contains("test-example-key"))

            return try reply(for: request, body: #"{"choices":[{"message":{"content":" 海水含有溶解的盐分。 "}}]}"#)
        }

        #expect(answer == "海水含有溶解的盐分。")
    }

    @Test("A cloud provider requires a safe API key; loopback can use a local model without one")
    func validatesTransportAndCredentials() async throws {
        for address in ["http://provider.example/v1", "https://user:secret@provider.example/v1",
                        "https://provider.example/v1?key=secret"] {
            #expect(throws: AgentJudgeClient.Error.invalidEndpoint) {
                try LauncherAIClient.Endpoint(address)
            }
        }

        let remote = try LauncherAIClient.Endpoint("https://provider.example/v1")
        for (key, error): (String?, LauncherAIClient.Error) in [
            (nil, .missingAPIKey), ("not\r\nsafe", .invalidAPIKey),
        ] {
            let configuration = LauncherAIClient.Configuration(endpoint: remote, model: "example", apiKey: key)
            await #expect(throws: error) {
                try await LauncherAIClient.answer("Hello", configuration: configuration) { _ in
                    Issue.record("Invalid credentials reached the network")
                    throw CancellationError()
                }
            }
        }

        let local = LauncherAIClient.Configuration(
            endpoint: try .init("http://127.0.0.1:11434/v1"),
            model: "local",
            apiKey: nil
        )
        let answer = try await LauncherAIClient.answer("Hello", configuration: local) { request in
            #expect(request.url?.absoluteString == "http://127.0.0.1:11434/v1/chat/completions")
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
            return try reply(for: request, body: #"{"choices":[{"message":{"content":"Hi"}}]}"#)
        }
        #expect(answer == "Hi")
    }

    @Test("Model discovery uses the normalized API root and reads unique selectable IDs")
    func listsModels() async throws {
        let endpoint = try LauncherAIClient.Endpoint("https://provider.example/gateway/v1/chat/completions/")
        let models = try await LauncherAIClient.listModels(endpoint: endpoint, apiKey: " test-example-key ") { request in
            #expect(request.url?.absoluteString == "https://provider.example/gateway/v1/models")
            #expect(request.httpMethod == "GET")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-example-key")
            #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
            #expect(request.httpBody == nil)
            return try reply(for: request, body: """
                {"object":"list","data":[{"id":"z-model"},{"id":"a-model","owned_by":"provider"},\
                {"id":"a-model"},{"id":12},{"id":""},{"id":" padded "},{"id":"x\\u0009y"},{"other":"field"}]}
                """)
        }
        #expect(models == ["a-model", "z-model"])
    }

    @Test("Discovery distinguishes an empty catalog from unsupported, denied, or unsafe requests")
    func handlesCatalogFailures() async throws {
        let local = try LauncherAIClient.Endpoint("http://127.0.0.1:11434/v1")
        let empty = try await LauncherAIClient.listModels(endpoint: local, apiKey: nil) { request in
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
            return try reply(for: request, body: #"{"data":[]}"#)
        }
        #expect(empty.isEmpty)

        let remote = try LauncherAIClient.Endpoint("https://provider.example/v1")
        for (key, error): (String?, LauncherAIClient.Error) in [(nil, .missingAPIKey), ("one\ntwo", .invalidAPIKey)] {
            await #expect(throws: error) {
                try await LauncherAIClient.listModels(endpoint: remote, apiKey: key) { _ in
                    Issue.record("Invalid credentials reached the network")
                    throw CancellationError()
                }
            }
        }
        await #expect(throws: LauncherAIClient.Error.invalidResponse) {
            try await LauncherAIClient.listModels(endpoint: remote, apiKey: "test-example-key") { request in
                try reply(for: request, body: #"{"not-a-catalog":[]}"#)
            }
        }
        await #expect(throws: LauncherAIClient.Error.httpStatus(401)) {
            try await LauncherAIClient.listModels(endpoint: remote, apiKey: "test-example-key") { request in
                try reply(for: request, status: 401, body: #"{"error":"private provider response"}"#)
            }
        }
    }

    @Test("A compatible reply can contain text parts or a refusal, but never reveals reasoning fields")
    func handlesCompletionVariants() async throws {
        let configuration = LauncherAIClient.Configuration(
            endpoint: try .init("https://provider.example/v1"),
            model: "example",
            apiKey: "test-example-key"
        )
        let answer = try await LauncherAIClient.answer("Hello", configuration: configuration) { request in
            try reply(for: request, body: """
                {"choices":[{"message":{"content":null,"reasoning_content":"hidden","refusal":"No."}},\
                {"message":{"content":[{"type":"reasoning","text":"hidden"},\
                {"type":"text","text":" Hi. "},{"type":"output_text","text":" How can I help? "}]}}]}
                """)
        }
        #expect(answer == "Hi.\nHow can I help?")
        let refusal = try await LauncherAIClient.answer("Hello", configuration: configuration) { request in
            try reply(for: request, body: #"{"choices":[{"message":{"content":null,"refusal":" I cannot help with that. "}}]}"#)
        }
        #expect(refusal == "I cannot help with that.")
    }

    @Test("Provider failures don't surface the raw provider response and cancellation is preserved")
    func handlesProviderFailures() async throws {
        let configuration = LauncherAIClient.Configuration(
            endpoint: try .init("https://provider.example/v1"),
            model: "example",
            apiKey: "test-example-key"
        )
        await #expect(throws: LauncherAIClient.Error.httpStatus(429)) {
            try await LauncherAIClient.answer("Hello", configuration: configuration) { request in
                try reply(for: request, status: 429, body: #"{"error":"secret from provider"}"#)
            }
        }
        await #expect(throws: LauncherAIClient.Error.emptyAnswer) {
            try await LauncherAIClient.answer("Hello", configuration: configuration) { request in
                try reply(for: request, body: #"{"choices":[{"message":{"content":null,"reasoning_content":"hidden"}}]}"#)
            }
        }
        await #expect(throws: LauncherAIClient.Error.invalidResponse) {
            try await LauncherAIClient.answer("Hello", configuration: configuration) { request in
                try reply(for: request, body: #"{"error":"wrong response format"}"#)
            }
        }
        await #expect(throws: LauncherAIClient.Error.network) {
            try await LauncherAIClient.answer("Hello", configuration: configuration) { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
        await #expect(throws: CancellationError.self) {
            try await LauncherAIClient.answer("Hello", configuration: configuration) { _ in
                throw URLError(.cancelled)
            }
        }
    }

    @Test("ChatMessage preserves role and content through Codable round-trip")
    func encodesChatMessage() throws {
        let original = [
            LauncherAIClient.ChatMessage(role: .user, content: "First question"),
            LauncherAIClient.ChatMessage(role: .assistant, content: "First answer"),
        ]
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode([LauncherAIClient.ChatMessage].self, from: data)
        #expect(decoded == original)
        let objects = try #require(JSONSerialization.jsonObject(with: data) as? [[String: String]])
        #expect(objects == [
            ["role": "user", "content": "First question"],
            ["role": "assistant", "content": "First answer"],
        ])
    }
}

private func reply(for request: URLRequest, status: Int = 200, body: String) throws -> (Data, HTTPURLResponse) {
    let url = try #require(request.url)
    let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
    return (Data(body.utf8), response)
}
