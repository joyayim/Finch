import AppKit
import EventKit
import Foundation
import Observation

public struct MeetingLink: Equatable, Sendable {
    public let platform: String
    public let url: URL
    public let accentHex: String

    public init(platform: String, url: URL, accentHex: String) {
        self.platform = platform
        self.url = url
        self.accentHex = accentHex
    }
}

public struct CalendarEventItem: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let calendarColorHex: String
    public let location: String?
    public let meetingLink: MeetingLink?
    public let isDemo: Bool
    public let isAllDay: Bool

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        calendarColorHex: String,
        location: String? = nil,
        meetingLink: MeetingLink? = nil,
        isDemo: Bool = false,
        isAllDay: Bool = false
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.calendarColorHex = calendarColorHex
        self.location = location
        self.meetingLink = meetingLink
        self.isDemo = isDemo
        self.isAllDay = isAllDay
    }

    public var minutesUntil: Int {
        Int(ceil(startDate.timeIntervalSinceNow / 60.0))
    }

    public var timeRangeLabel: String {
        if isAllDay { return L10n.calendarAllDayShort(L10n.currentLanguage) }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return "\(formatter.string(from: startDate)) – \(formatter.string(from: endDate))"
    }

    public var countdownLabel: String {
        let lang = L10n.currentLanguage
        if isAllDay { return L10n.calendarAllDay(lang) }
        let mins = minutesUntil
        if mins <= 0 && endDate > Date() {
            return L10n.compactInProgress(lang)
        } else if mins <= 1 {
            return L10n.calendarSoon(lang)
        } else if mins < 60 {
            return L10n.minutesLater(mins, lang: lang)
        } else {
            let h = mins / 60
            let m = mins % 60
            return L10n.hoursLater(h, minutes: m, lang: lang)
        }
    }
}

private struct PersistedLocalEvent: Codable {
    var id: String
    var title: String
    var startDate: Date
    var endDate: Date
    var calendarColorHex: String
    var location: String?
    var isAllDay: Bool
}

public enum MeetingLinkExtractor {
    private static let patterns: [(String, String, String)] = [
        ("Google Meet", #"https://meet\.google\.com/[a-zA-Z0-9\-]+"#, "#34D399"),
        ("Zoom", #"https://(?:[a-zA-Z0-9\-]+\.)?zoom\.us/[a-zA-Z0-9/\-?_=&%]+"#, "#38BDF8"),
        ("Teams", #"https://teams\.microsoft\.com/l/meetup-join/[^\s<>"]+"#, "#818CF8"),
        ("Webex", #"https://(?:[a-zA-Z0-9\-]+\.)?webex\.com/[^\s<>"]+"#, "#2DD4BF"),
        ("飞书会议", #"https://vc\.feishu\.cn/[^\s<>"]+"#, "#60A5FA"),
        ("腾讯会议", #"https://meeting\.tencent\.com/[^\s<>"]+"#, "#3B82F6")
    ]

    public static func extract(from fields: [String?]) -> MeetingLink? {
        let combined = fields.compactMap { $0 }.joined(separator: " \n ")
        guard !combined.isEmpty else { return nil }
        for (platform, pattern, hex) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(combined.startIndex..<combined.endIndex, in: combined)
                if let match = regex.firstMatch(in: combined, range: range),
                   let urlRange = Range(match.range, in: combined),
                   let url = URL(string: String(combined[urlRange])) {
                    return MeetingLink(platform: platform, url: url, accentHex: hex)
                }
            }
        }
        return nil
    }
}

@MainActor
@Observable
public final class CalendarService {
    public var events: [CalendarEventItem] = []
    public var selectedDate: Date = Date()
    public var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)
    public var demoModeEnabled: Bool = false
    public var lastError: String?

    private let store = EKEventStore()
    private let localEventsURL: URL
    private var localEvents: [CalendarEventItem] = []
    private var storeObserver: NSObjectProtocol?
    private var refreshTimer: Timer?

    public init(storageDirectory: URL? = nil) {
        let baseDir: URL
        if let storageDirectory {
            baseDir = storageDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("Finch", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.localEventsURL = baseDir.appendingPathComponent("local_events.json")
        loadLocalEvents()
        refresh()
    }

    public var nextMeeting: CalendarEventItem? {
        events.first(where: { !$0.isAllDay && $0.endDate > Date() })
    }

    public var hasFullAccess: Bool {
        authorizationStatus == .fullAccess
    }

    public func setDemoMode(_ enabled: Bool) {
        demoModeEnabled = enabled
        refresh()
    }

    public func start() {
        stop()
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        refresh()

        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    public func stop() {
        if let obs = storeObserver {
            NotificationCenter.default.removeObserver(obs)
            storeObserver = nil
        }
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    public func requestAccess() async {
        do {
            let granted = try await store.requestFullAccessToEvents()
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
            lastError = granted ? nil : L10n.calendarPermissionError(L10n.currentLanguage)
            refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    public func openSystemCalendarSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    public func refresh() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        if authorizationStatus == .fullAccess {
            let now = Date()
            let cal = Calendar.current
            let start = cal.date(byAdding: .day, value: -7, to: now) ?? now.addingTimeInterval(-7 * 86400)
            let end = cal.date(byAdding: .day, value: 35, to: now) ?? now.addingTimeInterval(35 * 86400)
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            let ekEvents = store.events(matching: predicate)
                .sorted { $0.startDate < $1.startDate }

            let mapped = ekEvents.prefix(100).map { ev in
                let link = MeetingLinkExtractor.extract(from: [
                    ev.url?.absoluteString,
                    ev.location,
                    ev.notes
                ])
                let hex = Self.hexString(from: ev.calendar?.color) ?? "#38BDF8"
                return CalendarEventItem(
                    id: ev.eventIdentifier ?? UUID().uuidString,
                    title: ev.title ?? L10n.calendarUntitled(L10n.currentLanguage),
                    startDate: ev.startDate,
                    endDate: ev.endDate,
                    calendarColorHex: hex,
                    location: ev.location,
                    meetingLink: link,
                    isDemo: false,
                    isAllDay: ev.isAllDay
                )
            }
            events = Array(mapped)
            return
        }

        if demoModeEnabled {
            refreshDemoEvents()
        } else {
            events = localEvents.sorted { $0.startDate < $1.startDate }
        }
    }

    public func joinMeeting(_ event: CalendarEventItem) {
        guard let url = event.meetingLink?.url else { return }
        NSWorkspace.shared.open(url)
    }

    public func events(on date: Date) -> [CalendarEventItem] {
        let cal = Calendar.current
        return events
            .filter { cal.isDate($0.startDate, inSameDayAs: date) }
            .sorted { $0.startDate < $1.startDate }
    }

    public func hasEvents(on date: Date) -> Bool {
        let cal = Calendar.current
        return events.contains { cal.isDate($0.startDate, inSameDayAs: date) }
    }

    public func addQuickEvent(title: String, date: Date, durationMinutes: Int = 30) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let start = date
        let end = start.addingTimeInterval(TimeInterval(durationMinutes * 60))

        if authorizationStatus == .fullAccess {
            let ek = EKEvent(eventStore: store)
            ek.title = trimmed
            ek.startDate = start
            ek.endDate = end
            ek.calendar = store.defaultCalendarForNewEvents
            try? store.save(ek, span: .thisEvent)
            refresh()
            return
        }

        let item = CalendarEventItem(
            id: "quick-\(UUID().uuidString)",
            title: trimmed,
            startDate: start,
            endDate: end,
            calendarColorHex: "#F97316",
            location: L10n.calendarLocalLocation(L10n.currentLanguage),
            meetingLink: nil,
            isDemo: false,
            isAllDay: false
        )
        localEvents.append(item)
        saveLocalEvents()
        if !demoModeEnabled {
            events = localEvents.sorted { $0.startDate < $1.startDate }
        } else {
            events.append(item)
            events.sort { $0.startDate < $1.startDate }
        }
    }

    private func loadLocalEvents() {
        guard let data = try? Data(contentsOf: localEventsURL),
              let decoded = try? JSONDecoder().decode([PersistedLocalEvent].self, from: data) else {
            localEvents = []
            return
        }
        localEvents = decoded.map {
            CalendarEventItem(
                id: $0.id,
                title: $0.title,
                startDate: $0.startDate,
                endDate: $0.endDate,
                calendarColorHex: $0.calendarColorHex,
                location: $0.location,
                meetingLink: nil,
                isDemo: false,
                isAllDay: $0.isAllDay
            )
        }
    }

    private func saveLocalEvents() {
        let encoded = localEvents.map {
            PersistedLocalEvent(
                id: $0.id,
                title: $0.title,
                startDate: $0.startDate,
                endDate: $0.endDate,
                calendarColorHex: $0.calendarColorHex,
                location: $0.location,
                isAllDay: $0.isAllDay
            )
        }
        if let data = try? JSONEncoder().encode(encoded) {
            try? data.write(to: localEventsURL, options: .atomic)
        }
    }

    private func refreshDemoEvents() {
        let now = Date()
        events = [
            CalendarEventItem(
                id: "demo-meeting-1",
                title: "触屏版 MacBook 灵动岛设计评审",
                startDate: now.addingTimeInterval(8 * 60),
                endDate: now.addingTimeInterval(53 * 60),
                calendarColorHex: "#34D399",
                location: "Google Meet · 线上",
                meetingLink: MeetingLink(
                    platform: "Google Meet",
                    url: URL(string: "https://meet.google.com/abc-defg-hij")!,
                    accentHex: "#34D399"
                ),
                isDemo: true
            ),
            CalendarEventItem(
                id: "demo-meeting-2",
                title: "AI Agent Hook 协议与审批流同步",
                startDate: now.addingTimeInterval(95 * 60),
                endDate: now.addingTimeInterval(140 * 60),
                calendarColorHex: "#38BDF8",
                location: "Zoom Conference",
                meetingLink: MeetingLink(
                    platform: "Zoom",
                    url: URL(string: "https://zoom.us/j/98765432100")!,
                    accentHex: "#38BDF8"
                ),
                isDemo: true
            ),
            CalendarEventItem(
                id: "demo-meeting-3",
                title: "PROLED XDR 视觉材质走查",
                startDate: now.addingTimeInterval(220 * 60),
                endDate: now.addingTimeInterval(265 * 60),
                calendarColorHex: "#A78BFA",
                location: "Studio A",
                meetingLink: nil,
                isDemo: true
            )
        ]
    }

    private static func hexString(from color: NSColor?) -> String? {
        guard let color = color?.usingColorSpace(.sRGB) else { return nil }
        let r = Int(color.redComponent * 255)
        let g = Int(color.greenComponent * 255)
        let b = Int(color.blueComponent * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
