import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher AI Action Routing")
struct LauncherAIActionRoutingTests {
    @Test("Only explicit Finch workbench requests resolve directly")
    func opensWorkbench() {
        for query in [
            "打开工作台", "打开 Finch 工作台", "請展開 Finch 工作臺", "open the Finch workspace", "Could you open Finch?",
            "我想让 Finch Agent 帮我打开 Finch 工作台", "帮我把 Finch 工作台打开", "我想打开一下 Finch 工作台",
        ] {
            #expect(LauncherAIActionRouting.intent(for: query) == .workbench, Comment(rawValue: query))
        }
    }

    @Test("Open intents preserve the exact target and whether the user specified Finch")
    func preservesNamedTargets() {
        #expect(LauncherAIActionRouting.intent(for: "帮我打开 Safari") == .open(target: "Safari", inWorkbench: false))
        #expect(LauncherAIActionRouting.intent(for: "可以帮我打开 Safari 吗？") == .open(target: "Safari", inWorkbench: false))
        #expect(LauncherAIActionRouting.intent(for: "請在 Finch 工作臺內打開「文件倉」") == .open(target: "文件倉", inWorkbench: true))
        #expect(LauncherAIActionRouting.intent(for: "打开 Finch 工作台里的文件仓") == .open(target: "文件仓", inWorkbench: true))
        #expect(LauncherAIActionRouting.intent(for: "我想在 Finch 工作台内打开文件仓") == .open(target: "文件仓", inWorkbench: true))
        #expect(LauncherAIActionRouting.intent(for: "Open Calendar in Finch") == .open(target: "Calendar", inWorkbench: true))
        #expect(LauncherAIActionRouting.intent(for: "I’d like you to open Calendar in Finch") == .open(target: "Calendar", inWorkbench: true))
        #expect(LauncherAIActionRouting.intent(for: "please open '~/Downloads/Meeting Notes.txt'") == .open(target: "~/Downloads/Meeting Notes.txt", inWorkbench: false))
        #expect(LauncherAIActionRouting.intent(for: "open https://example.org/help?topic=finch#setup") ==
                .open(target: "https://example.org/help?topic=finch#setup", inWorkbench: false))
    }

    @Test("Informational, quoted, and chained requests do not become actions", arguments: [
        "如何打开 Finch 工作台？", "打开 Finder 怎么操作？", "打开 Finder 是什么操作", "How do I open Notes?",
        "Can you explain how to open Notes?", "What does 'open Calendar' mean?", "'open Calendar'",
        "告诉我“打开工作台”这句什么意思", "打开 Safari，然后删除历史记录",
        "open Notes; close Finder", "open Notes then launch Finder", "opening Notes", "show how to open Notes", "打开",
        "我想知道怎么打开 Finch 工作台",
    ])
    func ignoresQuestionsAndCompoundRequests(_ query: String) {
        #expect(LauncherAIActionRouting.intent(for: query) == nil)
    }

    @Test("Exact candidates exclude unrelated fuzzy hits and respect in-Finch scope")
    func matchesCandidateTargets() {
        let calendar = LauncherSearchResult(url: URL(fileURLWithPath: "/Applications/Calendar.app"), title: "Calendar", kind: .application)
        let calendarTab = LauncherSearchResult(command: .tab(.calendar), title: "日历", iconName: "calendar", keywords: ["Calendar"])
        let planner = LauncherSearchResult(url: URL(fileURLWithPath: "/Applications/Calendar Planner.app"), title: "Calendar Planner", kind: .application)
        let candidates = [calendar, planner, calendarTab, calendar]

        #expect(LauncherAIActionRouting.matchingCandidates(candidates, target: "ＣＡＬＥＮＤＡＲ", inWorkbench: false) == [calendar, calendarTab])
        #expect(LauncherAIActionRouting.matchingCandidates(candidates, target: "Calendar", inWorkbench: true) == [calendarTab])
        #expect(LauncherAIActionRouting.matchingCandidates(candidates, target: "Calendar.app", inWorkbench: false) == [calendar])
        #expect(LauncherAIActionRouting.matchingCandidates(candidates, target: "/Applications/Calendar.app", inWorkbench: false) == [calendar])
        #expect(LauncherAIActionRouting.matchingCandidates(candidates, target: "Calend", inWorkbench: false).isEmpty)
    }
}
