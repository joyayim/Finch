import XCTest
@testable import FinchKit

@MainActor
final class RaycastUtilitiesTests: XCTestCase {
    // MARK: - Calculator Expressions

    func testMathExpressions() {
        let paren = LauncherCalculatorService.evaluate("(128 * 16) / 4")
        XCTAssertNotNil(paren)
        XCTAssertEqual(paren?.value ?? 0, 512, accuracy: 1e-6)
        XCTAssertEqual(paren?.formattedResult, "512")

        let percentOf = LauncherCalculatorService.evaluate("15% of 320")
        XCTAssertNotNil(percentOf)
        XCTAssertEqual(percentOf?.value ?? 0, 48, accuracy: 1e-6)
        XCTAssertEqual(percentOf?.formattedResult, "48")

        let power = LauncherCalculatorService.evaluate("2^10")
        XCTAssertNotNil(power)
        XCTAssertEqual(power?.value ?? 0, 1024, accuracy: 1e-6)
        XCTAssertEqual(power?.formattedResult, "1024")

        let addPercent = LauncherCalculatorService.evaluate("200 + 15%")
        XCTAssertEqual(addPercent?.value ?? 0, 230, accuracy: 1e-6)

        let modulo = LauncherCalculatorService.evaluate("17 % 5")
        XCTAssertEqual(modulo?.value ?? 0, 2, accuracy: 1e-6)

        let division = LauncherCalculatorService.evaluate("5 / 2")
        XCTAssertEqual(division?.formattedResult, "2.5")

        let funcEval = LauncherCalculatorService.evaluate("sqrt(144) + 8")
        XCTAssertEqual(funcEval?.formattedResult, "20")
    }

    func testMalformedOrPlainQueriesReturnNil() {
        XCTAssertNil(LauncherCalculatorService.evaluate(""))
        XCTAssertNil(LauncherCalculatorService.evaluate("42"))
        XCTAssertNil(LauncherCalculatorService.evaluate("128 * "))
        XCTAssertNil(LauncherCalculatorService.evaluate("((1+2"))
        XCTAssertNil(LauncherCalculatorService.evaluate("/Users/test"))
        XCTAssertNil(LauncherCalculatorService.evaluate("10 / 0"))
    }

    // MARK: - Unit Conversions

    func testUnitConversions() {
        let kmToMi = LauncherCalculatorService.evaluate("100 km to mi")
        XCTAssertNotNil(kmToMi)
        XCTAssertEqual(kmToMi?.value ?? 0, 62.137119, accuracy: 1e-3)
        XCTAssertEqual(kmToMi?.formattedResult, "62.14 mi")

        let fToC = LauncherCalculatorService.evaluate("72 f to c")
        XCTAssertNotNil(fToC)
        XCTAssertEqual(fToC?.value ?? 0, 22.222222, accuracy: 1e-3)
        XCTAssertEqual(fToC?.formattedResult, "22.22 °C")

        let mbToGb = LauncherCalculatorService.evaluate("512 mb to gb")
        XCTAssertNotNil(mbToGb)
        XCTAssertEqual(mbToGb?.value ?? 0, 0.5, accuracy: 1e-6)
        XCTAssertEqual(mbToGb?.formattedResult, "0.5 GB")

        XCTAssertNil(LauncherCalculatorService.evaluate("100 km to kg"))
    }

    // MARK: - Window Management Geometry

    func testWindowManagementTargetFrames() {
        let main = CGRect(x: 0, y: 24, width: 1440, height: 876)
        let secondary = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

        XCTAssertEqual(
            WindowManagementService.targetFrame(for: .leftHalf, currentWindowFrame: nil, visibleFrames: [main]),
            CGRect(x: 0, y: 24, width: 720, height: 876)
        )
        XCTAssertEqual(
            WindowManagementService.targetFrame(for: .rightHalf, currentWindowFrame: nil, visibleFrames: [main]),
            CGRect(x: 720, y: 24, width: 720, height: 876)
        )
        XCTAssertEqual(
            WindowManagementService.targetFrame(for: .topHalf, currentWindowFrame: nil, visibleFrames: [main]),
            CGRect(x: 0, y: 24, width: 1440, height: 438)
        )
        XCTAssertEqual(
            WindowManagementService.targetFrame(for: .bottomHalf, currentWindowFrame: nil, visibleFrames: [main]),
            CGRect(x: 0, y: 462, width: 1440, height: 438)
        )
        XCTAssertEqual(
            WindowManagementService.targetFrame(for: .maximize, currentWindowFrame: nil, visibleFrames: [main]),
            main
        )

        let centered = WindowManagementService.targetFrame(for: .center, currentWindowFrame: nil, visibleFrames: [main])
        XCTAssertEqual(centered.width, (1440 * 0.70).rounded(), accuracy: 1)
        XCTAssertEqual(centered.height, (876 * 0.70).rounded(), accuracy: 1)
        XCTAssertEqual(centered.midX, main.midX, accuracy: 1)
        XCTAssertEqual(centered.midY, main.midY, accuracy: 1)

        let next = WindowManagementService.targetFrame(
            for: .nextDisplay,
            currentWindowFrame: CGRect(x: 100, y: 100, width: 700, height: 500),
            visibleFrames: [main, secondary],
            currentScreenIndex: 0
        )
        XCTAssertTrue(secondary.contains(next))

        let quartz = WindowManagementService.quartzRect(
            fromAppKitRect: CGRect(x: 0, y: 0, width: 1440, height: 876),
            primaryScreenHeight: 900
        )
        XCTAssertEqual(quartz, CGRect(x: 0, y: 24, width: 1440, height: 876))
    }

    // MARK: - Snippets & Quicklinks

    func testSnippetPlaceholderExpansion() {
        var components = DateComponents()
        components.year = 2027
        components.month = 1
        components.day = 2
        let fixedDate = Calendar(identifier: .gregorian).date(from: components)!

        let expanded = SnippetsAndQuicklinksService.expandSnippet(
            "Today: {date} | Paste: {clipboard}",
            now: fixedDate,
            clipboardText: "literal {date} value"
        )
        XCTAssertEqual(expanded, "Today: 2027-01-02 | Paste: literal {date} value")
    }

    func testQuicklinkURLExpansion() {
        let simple = SnippetsAndQuicklinksService.expandQuicklinkURL(
            template: "https://github.com/search?q={query}",
            query: "swiftui"
        )
        XCTAssertEqual(simple?.absoluteString, "https://github.com/search?q=swiftui")

        let escaped = SnippetsAndQuicklinksService.expandQuicklinkURL(
            template: "https://github.com/search?q={query}",
            query: "c++ & rust"
        )
        XCTAssertEqual(escaped?.absoluteString, "https://github.com/search?q=c%2B%2B%20%26%20rust")
    }

    func testSnippetsQuicklinksCRUDAndLauncherPriority() {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("finch_raycast_tests_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let service = SnippetsAndQuicklinksService(storageFileURL: tempURL, seedDefaultsIfMissing: true)
        let snip = service.createSnippet(
            name: "Standup Note",
            keyword: "standup",
            content: "Date: {date}\nBlockers: {clipboard}"
        )
        XCTAssertEqual(service.snippets.count, 1)

        _ = service.updateSnippet(
            id: snip.id,
            name: "Daily Standup",
            keyword: "standup",
            content: "Updated: {date}"
        )
        let reloaded = SnippetsAndQuicklinksService(storageFileURL: tempURL, seedDefaultsIfMissing: false)
        XCTAssertEqual(reloaded.snippets.first?.name, "Daily Standup")
        XCTAssertEqual(reloaded.matchSnippetPrefixQuery("snip stand")?.count, 1)
        XCTAssertEqual(reloaded.matchExactKeywordSnippet("standup")?.id, snip.id)

        let ghMatches = reloaded.matchParameterizedQuicklink("gh swiftui")
        XCTAssertEqual(ghMatches.first?.url.absoluteString, "https://github.com/search?q=swiftui")

        let launcher = LauncherSearchService(shortcutsService: reloaded)
        let calcTop = launcher.instantPriorityResults(for: "2^10")
        XCTAssertEqual(calcTop.first?.title, "= 1024")

        let ghTop = launcher.instantPriorityResults(for: "gh finch")
        XCTAssertEqual(ghTop.first?.subtitle, "https://github.com/search?q=finch")

        let snipTop = launcher.instantPriorityResults(for: "snip standup")
        XCTAssertEqual(snipTop.first?.title, "Daily Standup")

        XCTAssertTrue(reloaded.deleteSnippet(id: snip.id))
        XCTAssertTrue(reloaded.snippets.isEmpty)
    }
}
