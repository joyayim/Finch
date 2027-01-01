import Testing
@testable import FinchKit

@Suite("Launcher AI Query Routing")
struct LauncherAIQueryRoutingTests {
    @Test("Questions and calculations can get an AI answer", arguments: [
        "How do tides work?",
        "为什么天空是蓝色的",
        "光合作用",
        "  経度とは何ですか？ ",
        "mañana",
        "语法：如何使用逗号",
        "Story: a dragon falls asleep",
        "2.5 + 7",
        "3/4",
        "3/4是多少",
        "10 / 5",
    ])
    func acceptsPlainText(_ query: String) {
        #expect(LauncherAIQueryRouting.allowsAutomaticAnswer(for: query))
    }

    @Test("Paths, names that look like files, and addresses stay local", arguments: [
        "/Users/alex/Library/Notes",
        "~/Documents",
        "~alex/Documents",
        "./Quarterly report",
        "../private-data",
        #"C:\Users\alex\Notes"#,
        #"\\server\share"#,
        "docs/Quarterly",
        "Documents/",
        "2026/2027年财报",
        "查看 /Users/alex/notes",
        "查看：／Users／alex／notes",
        "file:///Users/alex/Notes",
        "report.pdf",
        "未归档 合同.docx",
        "foo.baz12",
        ".env",
        "archive.7z",
        "please open project/README",
        "https://example.com/private",
        "example.com",
        "127.0.0.1:8080",
        "2001:db8::1",
        "localhost:8080",
        "email me at person@example.com",
        "person@intranet",
    ])
    func protectsLocalLookingText(_ query: String) {
        #expect(!LauncherAIQueryRouting.allowsAutomaticAnswer(for: query))
    }

    @Test("Empty, one-character, and punctuation-only searches do not ask AI",
          arguments: ["", " \n\t ", " a ", "猫", "??", "+-", "😀"])
    func ignoresEmptyOrInsufficientText(_ query: String) {
        #expect(!LauncherAIQueryRouting.allowsAutomaticAnswer(for: query))
    }
}
