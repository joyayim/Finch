import CoreGraphics
import Foundation

public enum NookWidgetKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case pomodoro
    case audioMixer
    case systemStats
    case miniCalendar
    case quickNotes
    case todos
    case shortcuts
    case miniTerminal

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .pomodoro: "timer"
        case .audioMixer: "slider.horizontal.3"
        case .systemStats: "cpu"
        case .miniCalendar: "calendar"
        case .quickNotes: "note.text"
        case .todos: "checklist"
        case .shortcuts: "command"
        case .miniTerminal: "terminal.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .pomodoro: "#F59E0B"
        case .audioMixer: "#38BDF8"
        case .systemStats: "#34D399"
        case .miniCalendar: "#3B82F6"
        case .quickNotes: "#A78BFA"
        case .todos: "#38BDF8"
        case .shortcuts: "#34D399"
        case .miniTerminal: "#10B981"
        }
    }

    public var preferredWeight: CGFloat {
        switch self {
        case .pomodoro: 1.14
        case .audioMixer: 1.00
        case .systemStats: 0.78
        case .miniCalendar: 1.14
        case .quickNotes: 1.08
        case .todos: 1.14
        case .shortcuts: 0.94
        case .miniTerminal: 1.32
        }
    }

    public var minimumWidth: CGFloat {
        switch self {
        case .pomodoro: 172
        case .audioMixer: 152
        case .systemStats: 132
        case .miniCalendar: 172
        case .quickNotes: 158
        case .todos: 172
        case .shortcuts: 146
        case .miniTerminal: 204
        }
    }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        let text = switch self {
        case .pomodoro: LocalizedText("专注计时", "專注計時", "Focus Timer", "集中タイマー")
        case .audioMixer: LocalizedText("音频混音", "音訊混音", "Audio Mixer", "オーディオミキサー")
        case .systemStats: LocalizedText("系统状态", "系統狀態", "System Stats", "システム状態")
        case .miniCalendar: LocalizedText("迷你日历", "迷你行事曆", "Mini Calendar", "ミニカレンダー")
        case .quickNotes: LocalizedText("速记便签", "速記便籤", "Quick Notes", "クイックメモ")
        case .todos: LocalizedText("待办清单", "待辦清單", "To-Dos", "ToDo")
        case .shortcuts: LocalizedText("快捷指令", "捷徑指令", "Shortcuts", "ショートカット")
        case .miniTerminal: LocalizedText("迷你终端", "迷你終端機", "Mini Terminal", "ミニターミナル")
        }
        return resolveNookText(text, in: lang)
    }
}

func resolveNookText(_ text: LocalizedText, in lang: ResolvedLanguage) -> String {
    let id = lang.locale.identifier.lowercased()
    if id.hasPrefix("ja") {
        return text.ja
    }
    if id.hasPrefix("zh-hant") || id.hasPrefix("zh_hant") || id.hasPrefix("zh-tw") || id.hasPrefix("zh-hk") || id.hasPrefix("zh-mo") {
        return text.zhHant
    }
    if id.hasPrefix("zh") {
        return text.zhHans
    }
    return text.en
}

public struct NookWidgetLayout: Codable, Equatable, Sendable {
    public static let storageKey = "finch.nookWidgetLayout"
    public static let minSlots = 2
    public static let maxSlots = 6
    public static let defaultMaxSlots = 4
    public static let defaultActiveWidgets: [NookWidgetKind] = [
        .pomodoro,
        .audioMixer,
        .systemStats,
        .miniCalendar
    ]
    public static let defaultLayout = NookWidgetLayout()

    public var activeWidgets: [NookWidgetKind]
    public var maxSlots: Int

    private enum CodingKeys: String, CodingKey {
        case activeWidgets
        case maxSlots
    }

    public init(
        activeWidgets: [NookWidgetKind] = Self.defaultActiveWidgets,
        maxSlots: Int = Self.defaultMaxSlots
    ) {
        self.activeWidgets = activeWidgets
        self.maxSlots = maxSlots
        normalize()
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawWidgets = try container.decodeIfPresent([String].self, forKey: .activeWidgets)
            ?? Self.defaultActiveWidgets.map(\.rawValue)
        self.activeWidgets = rawWidgets.compactMap(NookWidgetKind.init(rawValue:))
        self.maxSlots = try container.decodeIfPresent(Int.self, forKey: .maxSlots) ?? Self.defaultMaxSlots
        normalize()
    }

    public mutating func normalize() {
        maxSlots = min(Self.maxSlots, max(Self.minSlots, maxSlots))

        var unique: [NookWidgetKind] = []
        for widget in activeWidgets where !unique.contains(widget) {
            unique.append(widget)
        }

        if unique.count > maxSlots {
            unique = Array(unique.prefix(maxSlots))
        }

        let minCount = min(maxSlots, Self.minSlots)
        if unique.count < minCount {
            let candidates = Self.defaultActiveWidgets + NookWidgetKind.allCases
            for candidate in candidates where !unique.contains(candidate) {
                unique.append(candidate)
                if unique.count >= minCount {
                    break
                }
            }
        }

        activeWidgets = unique
    }

    public var inactiveWidgets: [NookWidgetKind] {
        NookWidgetKind.allCases.filter { !activeWidgets.contains($0) }
    }

    public var canRemoveWidget: Bool {
        activeWidgets.count > Self.minSlots
    }

    public var canAddWidget: Bool {
        activeWidgets.count < Self.maxSlots && !inactiveWidgets.isEmpty
    }

    public mutating func setMaxSlots(_ count: Int) {
        maxSlots = min(Self.maxSlots, max(Self.minSlots, count))
        normalize()
    }

    public mutating func addWidget(_ kind: NookWidgetKind) {
        guard !activeWidgets.contains(kind), activeWidgets.count < Self.maxSlots else { return }
        if activeWidgets.count >= maxSlots {
            maxSlots = min(Self.maxSlots, activeWidgets.count + 1)
        }
        activeWidgets.append(kind)
        normalize()
    }

    public mutating func removeWidget(_ kind: NookWidgetKind) {
        guard activeWidgets.count > Self.minSlots else { return }
        activeWidgets.removeAll { $0 == kind }
        normalize()
    }

    public mutating func replaceWidget(at index: Int, with newKind: NookWidgetKind) {
        guard activeWidgets.indices.contains(index), !activeWidgets.contains(newKind) else { return }
        activeWidgets[index] = newKind
    }

    public mutating func moveWidget(_ kind: NookWidgetKind, by delta: Int) {
        guard let idx = activeWidgets.firstIndex(of: kind) else { return }
        let target = idx + delta
        guard activeWidgets.indices.contains(target) else { return }
        activeWidgets.swapAt(idx, target)
    }

    public mutating func resetToDefaults() {
        self = .defaultLayout
    }

    public static func load(from defaults: UserDefaults = .standard) -> NookWidgetLayout {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(NookWidgetLayout.self, from: data) else {
            return .defaultLayout
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    public static func resolveColumns(
        for widgets: [NookWidgetKind],
        availableWidth: CGFloat,
        spacing: CGFloat
    ) -> (widths: [CGFloat], needsScroll: Bool) {
        guard !widgets.isEmpty else { return ([], false) }

        let totalSpacing = CGFloat(max(0, widgets.count - 1)) * spacing
        let totalMin = widgets.reduce(CGFloat(0)) { $0 + $1.minimumWidth } + totalSpacing
        if totalMin > availableWidth {
            return (widgets.map(\.minimumWidth), true)
        }

        let usable = max(0, availableWidth - totalSpacing)
        var widths = Array(repeating: CGFloat(0), count: widgets.count)
        var locked = Array(repeating: false, count: widgets.count)
        var remainingWidth = usable

        while true {
            var remainingWeight: CGFloat = 0
            for idx in widgets.indices where !locked[idx] {
                remainingWeight += widgets[idx].preferredWeight
            }
            if remainingWeight <= 0 {
                break
            }

            var newlyLocked = false
            for idx in widgets.indices where !locked[idx] {
                let share = remainingWidth * (widgets[idx].preferredWeight / remainingWeight)
                if share < widgets[idx].minimumWidth {
                    widths[idx] = widgets[idx].minimumWidth
                    remainingWidth -= widgets[idx].minimumWidth
                    locked[idx] = true
                    newlyLocked = true
                }
            }

            if !newlyLocked {
                for idx in widgets.indices where !locked[idx] {
                    widths[idx] = remainingWidth * (widgets[idx].preferredWeight / remainingWeight)
                }
                break
            }
        }

        return (widths, false)
    }
}
