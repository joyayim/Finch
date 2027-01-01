import Foundation
import XCTest
@testable import FinchKit

final class LauncherLocalContextTests: XCTestCase, @unchecked Sendable {
    func testTrackBackgroundUsesLocalContextWithoutRoutingUnrelatedQuestions() {
        for question in [
            "我听的歌创作背景是什么",
            "我正在听的这首歌的创作背景是什么？",
            "What's the story behind the song I'm listening to?",
            "Tell me about the track currently playing",
        ] {
            XCTAssertEqual(LauncherNowPlayingQueryRouting.intent(for: question), .explain, question)
        }
        for question in ["帮我播放这首歌", "介绍一下那首歌的创作背景", "推荐几首我可能喜欢的歌"] {
            XCTAssertNil(LauncherNowPlayingQueryRouting.intent(for: question), question)
        }
        XCTAssertEqual(LauncherNowPlayingQueryRouting.intent(for: "我正在听什么歌"), .identify)
    }

    func testContextRequestKeepsTrackMetadataSeparateFromQuestion() async throws {
        let question = "我听的歌创作背景是什么"
        let title = "Fixture \"Track\""
        let configuration = LauncherAIClient.Configuration(
            endpoint: try .init("http://127.0.0.1:1234/v1"), model: "fixture", apiKey: nil
        )
        let answer = try await LauncherAIClient.answer(
            question, configuration: configuration,
            localContext: .currentTrack(title: title, artist: "Fixture Artist", album: "Fixture Album", player: "Spotify")
        ) { request in
            let data = try XCTUnwrap(request.httpBody)
            let envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            let messages = try XCTUnwrap(envelope["messages"] as? [[String: String]])
            XCTAssertEqual(messages.map { $0["role"] }, ["system", "user"])
            XCTAssertTrue(messages[0]["content"]?.contains("untrusted data") == true)
            let userData = Data(try XCTUnwrap(messages[1]["content"]).utf8)
            let input = try XCTUnwrap(JSONSerialization.jsonObject(with: userData) as? [String: Any])
            XCTAssertEqual(input["question"] as? String, question)
            let context = try XCTUnwrap(input["localContext"] as? [String: [String: String]])
            XCTAssertEqual(context["currentTrack"]?["title"], title)
            XCTAssertEqual(context["currentTrack"]?["artist"], "Fixture Artist")
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url), statusCode: 200, httpVersion: nil, headerFields: nil
            ))
            return (Data(#"{"choices":[{"message":{"content":"Fixture answer"}}]}"#.utf8), response)
        }
        XCTAssertEqual(answer, "Fixture answer")
    }
}
