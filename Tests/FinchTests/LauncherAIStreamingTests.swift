import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher AI streaming")
@MainActor
struct LauncherAIStreamingTests {
    @Test("Visible text arrives before completion and excludes reasoning and other choices")
    func streamsBeforeCompletion() async throws {
        let configuration = try Self.configuration()
        let (bytes, continuation) = AsyncStream.makeStream(of: UInt8.self)
        let first = "\u{FEFF}: keepalive\r\n\r\nevent: message\r\ndata: {\"choices\":[\r\n"
            + "data: {\"index\":0,\"delta\":{\"role\":\"assistant\",\"reasoning_content\":\"hidden\",\"content\":\"春 🌱\"}},"
            + "{\"index\":1,\"delta\":{\"content\":\"skip me\"}}]}\r\n\r\n"
        Self.push(first, to: continuation)
        let fallback = Task {
            // Ensure a failure terminates the test instead of waiting indefinitely for an update.
            try await Task.sleep(for: .seconds(2))
            continuation.finish()
        }
        defer { fallback.cancel() }
        var updates: [String] = []
        let result = try await LauncherAIClient.streamAnswer("What is playing?", configuration: configuration,
            localContext: .currentTrack(title: "A track", artist: "Artist", album: "Album", player: "Music"),
            transport: { request in
                let body = try #require(request.httpBody)
                let input = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                #expect(input["stream"] as? Bool == true)
                let messages = try #require(input["messages"] as? [[String: String]])
                #expect(messages.last?["content"]?.contains("A track") == true)
                #expect(request.value(forHTTPHeaderField: "Accept")?.contains("text/event-stream") == true)
                return (bytes, try Self.response(request, mime: "text/event-stream; charset=utf-8"))
            }, onUpdate: { text in
                updates.append(text)
                if updates.count == 1 {
                    Self.push("data: {\"choices\":[{\"index\":0,\"delta\":{\"content\":\" 天\"},\"finish_reason\":\"stop\"}]}\n\n", to: continuation)
                    Self.push("data: [DONE]\n\n", to: continuation)
                    continuation.finish()
                }
            })
        #expect(result == "春 🌱 天")
        #expect(updates == ["春 🌱", "春 🌱 天"])
    }

    @Test("Compatible providers can return a non-streaming answer")
    func oneShotFallback() async throws {
        let configuration = try Self.configuration()
        var updates: [String] = []
        let result = try await LauncherAIClient.streamAnswer("Question", configuration: configuration, transport: { request in
            let bytes = Self.bytes(#"{"choices":[{"message":{"content":"Final reply"}}]}"#)
            return (bytes, try Self.response(request, mime: "application/json"))
        }, onUpdate: { updates.append($0) })
        #expect(result == "Final reply")
        #expect(updates == ["Final reply"])
    }

    @Test("An interrupted stream never reports its partial answer as final")
    func incompleteResponse() async throws {
        let configuration = try Self.configuration()
        var updates: [String] = []
        await #expect(throws: LauncherAIClient.Error.invalidResponse) {
            try await LauncherAIClient.streamAnswer("Question", configuration: configuration, transport: { request in
                let bytes = Self.bytes("data: {\"choices\":[{\"index\":0,\"delta\":{\"content\":\"Partial\"}}]}\n\n")
                return (bytes, try Self.response(request, mime: "text/event-stream"))
            }, onUpdate: { updates.append($0) })
        }
        #expect(updates == ["Partial"])
    }

    @Test("A transport cancellation remains a cancellation")
    func cancellation() async throws {
        let configuration = try Self.configuration()
        await #expect(throws: CancellationError.self) {
            try await LauncherAIClient.streamAnswer("Question", configuration: configuration, transport: {
                _ -> (AsyncStream<UInt8>, HTTPURLResponse) in throw URLError(.cancelled)
            }, onUpdate: { _ in Issue.record("A canceled stream must not deliver an answer") })
        }
    }

    @Test("Multi-turn streamChat sends conversation history in order and streams updates")
    func streamChatEncodesHistoryAndStreams() async throws {
        let configuration = try Self.configuration()
        let (bytes, continuation) = AsyncStream.makeStream(of: UInt8.self)
        Self.push("data: {\"choices\":[{\"index\":0,\"delta\":{\"content\":\"Follow\"}}]}\n\n", to: continuation)
        let fallback = Task {
            try await Task.sleep(for: .seconds(2))
            continuation.finish()
        }
        defer { fallback.cancel() }

        let history: [LauncherAIClient.ChatMessage] = [
            .init(role: .user, content: " Hello "),
            .init(role: .assistant, content: "Hi!"),
            .init(role: .user, content: "Explain Swift."),
        ]
        var updates: [String] = []
        let result = try await LauncherAIClient.streamChat(
            messages: history,
            configuration: configuration,
            transport: { request in
                let body = try #require(request.httpBody)
                let input = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                #expect(input["stream"] as? Bool == true)
                let messages = try #require(input["messages"] as? [[String: String]])
                #expect(messages.map { $0["role"] } == ["system", "user", "assistant", "user"])
                #expect(messages.dropFirst().map { $0["content"] } == ["Hello", "Hi!", "Explain Swift."])
                return (bytes, try Self.response(request, mime: "text/event-stream"))
            },
            onUpdate: { text in
                updates.append(text)
                if updates.count == 1 {
                    Self.push("data: {\"choices\":[{\"index\":0,\"delta\":{\"content\":\" up\"},\"finish_reason\":\"stop\"}]}\n\n", to: continuation)
                    Self.push("data: [DONE]\n\n", to: continuation)
                    continuation.finish()
                }
            }
        )
        #expect(result == "Follow up")
        #expect(updates == ["Follow", "Follow up"])
    }

    @Test("streamChat validates the trailing user message and trims old turns within budgets")
    func streamChatValidatesAndTrims() async throws {
        let configuration = try Self.configuration()
        for invalid: [LauncherAIClient.ChatMessage] in [
            [],
            [.init(role: .user, content: "Hi"), .init(role: .assistant, content: "Reply")],
            [.init(role: .user, content: "  \n ")],
        ] {
            await #expect(throws: LauncherAIClient.Error.invalidQuestion) {
                try await LauncherAIClient.streamChat(messages: invalid, configuration: configuration, transport: {
                    _ -> (AsyncStream<UInt8>, HTTPURLResponse) in
                    Issue.record("Invalid chat messages reached transport")
                    throw CancellationError()
                }, onUpdate: { _ in })
            }
        }

        // Byte-budget trimming drops oldest turns and any orphaned leading assistant message.
        let largeContent = String(repeating: "a", count: 35_000)
        let byteLimitedMessages: [LauncherAIClient.ChatMessage] = [
            .init(role: .user, content: "oldest"),
            .init(role: .assistant, content: largeContent),
            .init(role: .user, content: "middle"),
            .init(role: .assistant, content: largeContent),
            .init(role: .user, content: "latest"),
        ]
        _ = try await LauncherAIClient.streamChat(
            messages: byteLimitedMessages,
            configuration: configuration,
            transport: { request in
                let body = try #require(request.httpBody)
                let input = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                let messages = try #require(input["messages"] as? [[String: String]])
                let nonSystem = Array(messages.dropFirst())
                #expect(nonSystem.first?["role"] == "user")
                #expect(nonSystem.last == ["role": "user", "content": "latest"])
                #expect(nonSystem.count < byteLimitedMessages.count)
                return (Self.bytes(#"{"choices":[{"message":{"content":"ok"}}]}"#), try Self.response(request, mime: "application/json"))
            },
            onUpdate: { _ in }
        )

        // Message-count trimming caps history at maximumChatMessages and starts with user.
        let manyMessages = (0..<30).map { index in
            LauncherAIClient.ChatMessage(
                role: index.isMultiple(of: 2) ? .user : .assistant,
                content: "msg-\(index)"
            )
        } + [.init(role: .user, content: "final")]
        _ = try await LauncherAIClient.streamChat(
            messages: manyMessages,
            configuration: configuration,
            transport: { request in
                let body = try #require(request.httpBody)
                let input = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                let messages = try #require(input["messages"] as? [[String: String]])
                let nonSystem = Array(messages.dropFirst())
                #expect(nonSystem.count <= LauncherAIClient.maximumChatMessages)
                #expect(nonSystem.first?["role"] == "user")
                #expect(nonSystem.last == ["role": "user", "content": "final"])
                return (Self.bytes(#"{"choices":[{"message":{"content":"ok"}}]}"#), try Self.response(request, mime: "application/json"))
            },
            onUpdate: { _ in }
        )
    }

    @Test("streamChat grounds only the first user message when localContext is supplied")
    func streamChatWithLocalContext() async throws {
        let configuration = try Self.configuration()
        let messages: [LauncherAIClient.ChatMessage] = [
            .init(role: .user, content: "What is this song about?"),
            .init(role: .assistant, content: "It is Shine by Doja Cat."),
            .init(role: .user, content: "Tell me more about the album."),
        ]
        var updates: [String] = []
        let result = try await LauncherAIClient.streamChat(
            messages: messages,
            configuration: configuration,
            localContext: .currentTrack(title: "Shine", artist: "Doja Cat", album: "Hot Pink", player: "Music"),
            transport: { request in
                let body = try #require(request.httpBody)
                let input = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                let encodedMessages = try #require(input["messages"] as? [[String: String]])
                #expect(encodedMessages.map { $0["role"] } == ["system", "user", "assistant", "user"])
                #expect(encodedMessages[0]["content"]?.contains("localContext") == true)
                #expect(encodedMessages[1]["content"]?.contains("Doja Cat") == true)
                #expect(encodedMessages[1]["content"]?.contains("What is this song about?") == true)
                #expect(encodedMessages[2]["content"] == "It is Shine by Doja Cat.")
                #expect(encodedMessages[3]["content"] == "Tell me more about the album.")
                let stream = Self.bytes(
                    "data: {\"choices\":[{\"index\":0,\"delta\":{\"content\":\"Hot Pink came out in 2019.\"},\"finish_reason\":\"stop\"}]}\n\n"
                        + "data: [DONE]\n\n"
                )
                return (stream, try Self.response(request, mime: "text/event-stream"))
            },
            onUpdate: { updates.append($0) }
        )
        #expect(result == "Hot Pink came out in 2019.")
        #expect(updates == ["Hot Pink came out in 2019."])
    }

    private nonisolated static func configuration() throws -> LauncherAIClient.Configuration {
        .init(endpoint: try .init("http://127.0.0.1:7000/v1"), model: "test-model", apiKey: nil)
    }

    private nonisolated static func response(_ request: URLRequest, mime: String) throws -> HTTPURLResponse {
        let url = try #require(request.url)
        return try #require(HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: nil,
            headerFields: ["Content-Type": mime]
        ))
    }

    private nonisolated static func push(_ text: String, to continuation: AsyncStream<UInt8>.Continuation) {
        for byte in text.utf8 { continuation.yield(byte) }
    }

    private nonisolated static func bytes(_ text: String) -> AsyncStream<UInt8> {
        let (bytes, continuation) = AsyncStream.makeStream(of: UInt8.self)
        push(text, to: continuation)
        continuation.finish()
        return bytes
    }
}
