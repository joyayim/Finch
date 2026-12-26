import SwiftUI

public struct NookWorkspaceView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    public var body: some View {
        HStack(spacing: 10) {
            pomodoroRulerCard
                .frame(width: 204)
            audioSlidersCard
                .frame(width: 180)
            dualSparklineTiles
                .frame(width: 140)
            miniCalendarCard
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, appState.widgetPadding + 2)
        .padding(.vertical, appState.widgetPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // 1. Pomodoro with draggable horizontal tick-mark ruler dial (NotchNook Pro 2.0 video 0:01)
    private var pomodoroRulerCard: some View {
        let amber = Color(hex: "#F59E0B")
        let presets = [10, 15, 20, 25, 30, 45]
        let selectedMinutes = Int((appState.widgets.pomodoroDuration / 60.0).rounded())

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 3) {
                    Button {
                        appState.widgets.startPomodoroPreset(minutes: 25, mode: .focus)
                    } label: {
                        Text(L10n.nookFocus(lang))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(appState.widgets.pomodoroMode == .focus ? .black : .white.opacity(0.65))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(appState.widgets.pomodoroMode == .focus ? amber : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        appState.widgets.startPomodoroPreset(minutes: 5, mode: .rest)
                    } label: {
                        Text(L10n.nookBreak(lang))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(appState.widgets.pomodoroMode == .rest ? .black : .white.opacity(0.65))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(appState.widgets.pomodoroMode == .rest ? Color(hex: "#34D399") : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text(appState.widgets.formattedPomodoro)
                    .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(amber)
            }

            // Draggable horizontal tick-mark ruler dial
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    VStack(spacing: 3) {
                        HStack(spacing: 0) {
                            ForEach(0..<29, id: \.self) { tick in
                                Rectangle()
                                    .fill(tick % 5 == 0 ? Color.white.opacity(0.55) : Color.white.opacity(0.22))
                                    .frame(width: 1.5, height: tick % 5 == 0 ? 15 : 8)
                                if tick < 28 { Spacer(minLength: 0) }
                            }
                        }
                        HStack {
                            ForEach([10, 20, 25, 35, 45], id: \.self) { m in
                                Text("\(m)")
                                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.42))
                                if m != 45 { Spacer() }
                            }
                        }
                    }

                    // Active orange indicator needle
                    let frac = min(1.0, max(0.0, (Double(selectedMinutes) - 10.0) / 35.0))
                    Capsule()
                        .fill(amber)
                        .frame(width: 3, height: 22)
                        .shadow(color: amber.opacity(0.75), radius: 5)
                        .offset(x: max(0, min(geo.size.width - 3, geo.size.width * frac - 1.5)), y: -6)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            let f = min(1.0, max(0.0, val.location.x / max(1, geo.size.width)))
                            let snapped = presets.min(by: { abs(Double($0) - (10.0 + f * 35.0)) < abs(Double($1) - (10.0 + f * 35.0)) }) ?? 25
                            if !appState.widgets.isPomodoroRunning {
                                appState.widgets.pomodoroDuration = TimeInterval(snapped * 60)
                                appState.widgets.pomodoroRemaining = appState.widgets.pomodoroDuration
                            }
                        }
                )
            }
            .frame(height: 36)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Button {
                    appState.widgets.togglePomodoro()
                } label: {
                    Text(appState.widgets.isPomodoroRunning ? L10n.nookPauseTimer(lang) : L10n.nookStartFocus(lang))
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(Capsule().fill(amber))
                }
                .buttonStyle(.plain)

                Button {
                    appState.widgets.resetPomodoro()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    // 2. Three stacked horizontal real macOS Audio / Volume pill sliders
    private var audioSlidersCard: some View {
        VStack(spacing: 8) {
            pillSlider(
                icon: appState.telemetry.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                label: L10n.nookSystemVolume(lang),
                value: appState.telemetry.outputVolume,
                tint: Color(hex: "#38BDF8")
            ) { newVal in
                appState.telemetry.setOutputVolume(newVal)
            }

            pillSlider(
                icon: "music.note",
                label: appState.telemetry.activeAudioAppName,
                value: appState.telemetry.playerVolume,
                tint: Color(hex: "#A855F7")
            ) { newVal in
                appState.telemetry.setPlayerVolume(newVal)
            }

            pillSlider(
                icon: "bell.fill",
                label: L10n.nookAlertVolume(lang),
                value: appState.telemetry.alertVolume,
                tint: Color(hex: "#34D399")
            ) { newVal in
                appState.telemetry.setAlertVolume(newVal)
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    private func pillSlider(
        icon: String,
        label: String,
        value: Double,
        tint: Color,
        onChange: @escaping (Double) -> Void
    ) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.08))
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.32))
                    .frame(width: max(22, geo.size.width * min(1, max(0, value))))
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(label)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                    Spacer()
                    Text("\(Int((value * 100).rounded()))%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                }
                .padding(.horizontal, 10)
            }
            .contentShape(Capsule(style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        onChange(min(1.0, max(0.0, val.location.x / max(1, geo.size.width))))
                    }
            )
        }
        .frame(height: 44)
    }

    // 3. Dual vertical Sparkline & Bar-Area status tiles (CPU & Real AI Quota / Memory)
    private var dualSparklineTiles: some View {
        let realProvider = appState.aiAgents.usageProviders.first
        return HStack(spacing: 8) {
            // CPU sparkline tile
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "cpu")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(hex: "#34D399"))
                Text("\(appState.telemetry.cpuPercent)%")
                    .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text("CPU")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer(minLength: 0)
                MiniSparkline(values: appState.telemetry.cpuHistory, strokeColor: Color(hex: "#34D399"))
                    .frame(height: 42)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .islandCard(cornerRadius: 16, tintOpacity: 0.06)

            // Real AI quota (only if reported via hook) or real macOS Memory pressure
            if let realProvider {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#FBBF24"))
                    Text("\(Int((realProvider.sessionPercent * 100).rounded()))%")
                        .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text("AI")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    Spacer(minLength: 0)
                    MiniBarArea(values: [realProvider.weeklyPercent, realProvider.sessionPercent], barColor: Color(hex: "#FBBF24"))
                        .frame(height: 42)
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .islandCard(cornerRadius: 16, tintOpacity: 0.06)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "memorychip")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                    Text("\(appState.telemetry.memoryPercent)%")
                        .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(L10n.nookMemory(lang))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    Spacer(minLength: 0)
                    MiniBarArea(values: Array(appState.telemetry.memoryHistory.suffix(7)), barColor: Color(hex: "#38BDF8"))
                        .frame(height: 42)
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .islandCard(cornerRadius: 16, tintOpacity: 0.06)
            }
        }
    }

    // 4. Mini 5-day Calendar strip + next meeting quick join
    private var miniCalendarCard: some View {
        let cal = Calendar.current
        let today = Date()
        let monthFmt = DateFormatter()
        let dayFmt = DateFormatter()
        let _ = {
            monthFmt.locale = lang.locale
            monthFmt.dateFormat = "MMM"
            dayFmt.locale = lang.locale
            dayFmt.dateFormat = "EEE"
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(monthFmt.string(from: today))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    appState.selectTab(.calendar)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                ForEach(-2...2, id: \.self) { delta in
                    let d = cal.date(byAdding: .day, value: delta, to: today) ?? today
                    let isToday = delta == 0
                    VStack(spacing: 2) {
                        Text(dayFmt.string(from: d).replacingOccurrences(of: "周", with: "").replacingOccurrences(of: "週", with: ""))
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(isToday ? .white : .white.opacity(0.46))
                        Text(String(format: "%02d", cal.component(.day, from: d)))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(isToday ? .white : .white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isToday ? Color(hex: "#3B82F6") : Color.white.opacity(0.05))
                    )
                }
            }

            Spacer(minLength: 0)

            if let next = appState.calendar.nextMeeting {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: next.calendarColorHex))
                        .frame(width: 6, height: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(next.title)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(next.countdownLabel)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()
                    if let link = next.meetingLink {
                        Button {
                            appState.calendar.joinMeeting(next)
                        } label: {
                            Text(L10n.nookJoinShort(lang))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color(hex: link.accentHex)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
            } else if !appState.calendar.hasFullAccess && appState.calendar.events.isEmpty {
                Button {
                    if appState.calendar.authorizationStatus == .notDetermined {
                        Task { await appState.calendar.requestAccess() }
                    } else {
                        appState.calendar.openSystemCalendarSettings()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(L10n.compactConnectCalendar(lang))
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 28)
                    .background(Capsule().fill(Color(hex: "#3B82F6").opacity(0.85)))
                }
                .buttonStyle(.plain)
            } else {
                Text(L10n.nookNoMeetingsToday(lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }
}

private struct MiniSparkline: View {
    let values: [Double]
    let strokeColor: Color

    var body: some View {
        GeometryReader { geo in
            let pts = values.enumerated().map { idx, v -> CGPoint in
                let x = values.count > 1 ? geo.size.width * CGFloat(idx) / CGFloat(values.count - 1) : 0
                let y = geo.size.height * (1.0 - CGFloat(min(1, max(0, v))))
                return CGPoint(x: x, y: y)
            }
            Path { path in
                guard let first = pts.first else { return }
                path.move(to: first)
                for p in pts.dropFirst() { path.addLine(to: p) }
            }
            .stroke(strokeColor, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct MiniBarArea: View {
    let values: [Double]
    let barColor: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<values.count, id: \.self) { idx in
                Capsule(style: .continuous)
                    .fill(barColor.opacity(idx == values.count - 1 ? 1.0 : 0.45))
                    .frame(maxWidth: .infinity, maxHeight: max(6, 40 * values[idx]))
            }
        }
    }
}
