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
