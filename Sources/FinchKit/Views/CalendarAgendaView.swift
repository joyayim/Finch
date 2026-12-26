import SwiftUI

public struct CalendarAgendaView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }
    private var coral: Color { Color(hex: "#F87171") }
    private var cal: Calendar { Calendar.current }

    public var body: some View {
        HStack(spacing: 16) {
            agendaColumn
                .frame(maxWidth: .infinity)

            Divider().overlay(Color.white.opacity(0.08)).padding(.vertical, 6)

            monthGridColumn
                .frame(width: 214)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var agendaColumn: some View {
        let selected = appState.calendar.selectedDate
        let dayEvents = appState.calendar.events(on: selected)
        let weekNum = cal.component(.weekOfYear, from: selected)
        let headerFormatter = DateFormatter()
        let _ = {
            headerFormatter.locale = lang.locale
            headerFormatter.dateFormat = "EEE d"
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(headerFormatter.string(from: selected))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(coral)
                Text("W\(weekNum)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
                Button {
                    appState.showNewPocketSheet.toggle()
                } label: {
                    Label(L10n.calendarNewEvent(lang), systemImage: "plus")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(coral)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(coral.opacity(0.16)))
                }
                .buttonStyle(.plain)
            }

            if !appState.calendar.hasFullAccess && !appState.demoModeEnabled {
                HStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(coral)
                    Text(L10n.calendarBannerPrompt(lang))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button {
                        if appState.calendar.authorizationStatus == .notDetermined {
                            Task { await appState.calendar.requestAccess() }
                        } else {
                            appState.calendar.openSystemCalendarSettings()
                        }
                    } label: {
                        Text(appState.calendar.authorizationStatus == .notDetermined ? L10n.calendarAuthorizeBtn(lang) : L10n.permOpenSettings(lang))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(coral))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .islandCard(cornerRadius: 10, tintOpacity: 0.08)
            }

            if appState.showNewPocketSheet {
                HStack(spacing: 6) {
                    TextField(L10n.calendarTitlePlaceholder(lang), text: $appState.newPocketName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white)
                        .onSubmit { saveQuickEvent() }
                    Button(L10n.calendarAdd(lang)) { saveQuickEvent() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(coral)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .islandCard(cornerRadius: 10, tintOpacity: 0.10)
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 7) {
                    if dayEvents.isEmpty {
                        Text(L10n.calendarEmptyDay(lang))
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.48))
                            .padding(.vertical, 6)
                    } else {
                        ForEach(dayEvents) { ev in
                            eventCard(ev)
                        }
                    }

                    let upcoming = appState.calendar.events.filter {
                        !cal.isDate($0.startDate, inSameDayAs: selected) && $0.endDate > Date()
                    }
                    if !upcoming.isEmpty {
                        Text(L10n.calendarUpcoming(lang))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.44))
                            .padding(.top, 4)
                        ForEach(upcoming.prefix(3)) { ev in
                            eventCard(ev)
                        }
                    }
                }
            }
        }
    }

    private func saveQuickEvent() {
        let title = appState.newPocketName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let targetDate = cal.isDateInToday(appState.calendar.selectedDate)
            ? Date().addingTimeInterval(3600)
            : cal.date(bySettingHour: 10, minute: 0, second: 0, of: appState.calendar.selectedDate) ?? appState.calendar.selectedDate
        appState.calendar.addQuickEvent(title: title, date: targetDate)
        appState.newPocketName = ""
        appState.showNewPocketSheet = false
    }

    private func eventCard(_ ev: CalendarEventItem) -> some View {
        HStack(spacing: 10) {
            Capsule(style: .continuous)
                .fill(Color(hex: ev.calendarColorHex))
                .frame(width: 3.5, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(ev.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(ev.isAllDay ? L10n.calendarAllDay(lang) : "\(ev.timeRangeLabel) · \(ev.countdownLabel)")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.56))
            }

            Spacer(minLength: 4)

            if let link = ev.meetingLink {
                Button {
                    appState.calendar.joinMeeting(ev)
                } label: {
                    Text(link.platform)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color(hex: link.accentHex)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .islandCard(cornerRadius: 11, tintOpacity: 0.065)
    }

    private var monthGridColumn: some View {
        let today = Date()
        let comps = cal.dateComponents([.year, .month], from: today)
        let firstOfMonth = cal.date(from: comps) ?? today
        let range = cal.range(of: .day, in: .month, for: firstOfMonth) ?? 1..<31
        // Shift Monday=0 ... Sunday=6
        let firstWeekday = (cal.component(.weekday, from: firstOfMonth) + 5) % 7
        let monthTitleFmt = DateFormatter()
        let _ = {
            monthTitleFmt.locale = lang.locale
            monthTitleFmt.dateFormat = "MMMM"
        }()

        let weekdays = lang.mondayFirstWeekdaySymbols

        return VStack(alignment: .trailing, spacing: 7) {
            Text(monthTitleFmt.string(from: firstOfMonth))
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(coral)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 5) {
                ForEach(weekdays, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }

                ForEach(0..<firstWeekday, id: \.self) { _ in
                    Color.clear.frame(height: 22)
                }

                ForEach(Array(range), id: \.self) { day in
                    let dayDate = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) ?? today
                    let isToday = cal.isDateInToday(dayDate)
                    let isSelected = cal.isDate(dayDate, inSameDayAs: appState.calendar.selectedDate)
                    let hasEvent = appState.calendar.hasEvents(on: dayDate)

                    Button {
                        appState.calendar.selectedDate = dayDate
                    } label: {
                        VStack(spacing: 1.5) {
                            Text("\(day)")
                                .font(.system(size: 10.5, weight: isToday || isSelected ? .bold : .medium, design: .rounded).monospacedDigit())
                                .foregroundStyle(isToday ? .white : (isSelected ? coral : .white.opacity(0.84)))
                                .frame(width: 22, height: 22)
                                .background {
                                    if isToday {
                                        Circle().fill(coral)
                                    } else if isSelected {
                                        Circle().strokeBorder(coral.opacity(0.8), lineWidth: 1)
                                    }
                                }
                            Circle()
                                .fill(hasEvent ? coral.opacity(0.9) : .clear)
                                .frame(width: 3, height: 3)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
