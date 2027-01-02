import SwiftUI

struct IslandCrownHeaderView: View {
    @Bindable var appState: AppState

    static let height: CGFloat = 36.0

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                leftShoulder
                    .frame(maxWidth: .infinity, maxHeight: Self.height, alignment: .leading)
                    .padding(.leading, 14)
                    .padding(.trailing, 8)

                // Pure empty safe zone aligned dead-center with the hardware Dynamic Island
                CameraCutoutMask(size: CGSize(width: appState.effectiveClearanceWidth, height: Self.height))

                rightShoulder
                    .frame(maxWidth: .infinity, maxHeight: Self.height, alignment: .trailing)
                    .padding(.leading, 8)
                    .padding(.trailing, 14)
            }
            .frame(height: Self.height)

            // Whisper-thin hairline separating the dark 36pt hardware crown from the translucent glass body
            LinearGradient(
                colors: [
                    .clear,
                    .white.opacity(0.08),
                    .white.opacity(0.04),
                    .white.opacity(0.08),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 0.5)
            .allowsHitTesting(false)
        }
        .frame(height: Self.height)
        .accessibilityDirectTouch(true)
    }

    @ViewBuilder
    private var leftShoulder: some View {
        if appState.expansionMode == .peek {
            peekStatusIndicator
        } else if appState.isLauncherPresented {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color(hex: "#8BD8B5"))
                Text(L10n.launcherTitle(lang))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
            }
        } else {
            HStack(spacing: 6) {
                HStack(spacing: 5.5) {
                    Image(systemName: appState.selectedTab.iconName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                    Text(appState.selectedTab.localizedTitle(in: lang))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))
                        .lineLimit(1)
                }

                secondaryActivityBadge
            }
        }
    }

    @ViewBuilder
    private var peekStatusIndicator: some View {
        if !appState.aiAgents.pendingApprovals.isEmpty {
            HStack(spacing: 5) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color(hex: "#FBBF24"))
                Text(L10n.compactPendingApproval(lang))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FDE68A"))
                    .lineLimit(1)
            }
        } else if appState.hasProcessingAgent {
            HStack(spacing: 5.5) {
                Circle()
                    .fill(Color(hex: "#34D399"))
                    .frame(width: 6, height: 6)
                    .shadow(color: Color(hex: "#34D399").opacity(0.85), radius: 3)
                Text(appState.aiAgents.shortPrimaryAgentName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
            }
        } else if appState.widgets.isPomodoroRunning {
            HStack(spacing: 5) {
                Image(systemName: "timer")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FBBF24"))
                Text(appState.widgets.formattedPomodoro)
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.90))
                    .lineLimit(1)
            }
        } else if appState.nowPlaying.hasActiveTrack {
            HStack(spacing: 5.5) {
                AudioSpectrumView(
                    bins: appState.nowPlaying.spectrumBins,
                    barCount: 3,
                    tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                    tintEnd: .white,
                    maxHeight: 10
                )
                Text(appState.nowPlaying.currentTrack.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(1)
            }
        } else {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                Text(L10n.dynamicIslandName(lang))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var secondaryActivityBadge: some View {
        if !appState.aiAgents.pendingApprovals.isEmpty && appState.selectedTab != .agents {
            Button {
                appState.selectTab(.agents)
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(Color(hex: "#FBBF24"))
                    Text("\(appState.aiAgents.pendingApprovals.count)")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Color(hex: "#FDE68A"))
                }
                .padding(.horizontal, 6)
                .frame(height: 18)
                .background(Capsule(style: .continuous).fill(Color(hex: "#FBBF24").opacity(0.16)))
            }
            .buttonStyle(.plain)
            .help(L10n.compactPendingApproval(lang))
        } else if appState.widgets.isPomodoroRunning && appState.selectedTab != .widgets {
            Button {
                appState.selectTab(.widgets)
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "timer")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#FBBF24"))
                    Text(appState.widgets.formattedPomodoro)
                        .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.90))
                }
                .padding(.horizontal, 6)
                .frame(height: 18)
                .background(Capsule(style: .continuous).fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
        } else if appState.nowPlaying.hasActiveTrack && appState.selectedTab != .lyrics {
            Button {
                appState.selectTab(.lyrics)
            } label: {
                AudioSpectrumView(
                    bins: appState.nowPlaying.spectrumBins,
                    barCount: 3,
                    tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                    tintEnd: .white,
                    maxHeight: 9
                )
                .padding(.horizontal, 6)
                .frame(height: 18)
                .background(Capsule(style: .continuous).fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var rightShoulder: some View {
        HStack(spacing: 6) {
            if appState.expansionMode == .peek {
                CrownIconButton(
                    systemImage: "arrow.up.left.and.arrow.down.right",
                    tint: .white.opacity(0.76),
                    tooltip: L10n.menuExpandFinch(lang),
                    action: { appState.expandFromActivePeek() }
                )
                CrownIconButton(
                    systemImage: "chevron.up",
                    tint: .white.opacity(0.76),
                    tooltip: L10n.actionCollapse(lang),
                    action: { appState.collapse() }
                )
            } else if appState.isLauncherPresented {
                CrownIconButton(
                    systemImage: "xmark",
                    tint: .white.opacity(0.78),
                    tooltip: L10n.actionCollapse(lang),
                    action: { appState.dismissLauncher() }
                )
            } else {
                CrownIconButton(
                    systemImage: "magnifyingglass",
                    tint: Color(hex: "#8BD8B5"),
                    tooltip: L10n.launcherTitle(lang),
                    action: { appState.toggleLauncher() }
                )
                CrownIconButton(
                    systemImage: appState.isLockedOpen ? "pin.fill" : "pin",
                    tint: appState.isLockedOpen ? Color(hex: "#38BDF8") : .white.opacity(0.72),
                    isActive: appState.isLockedOpen,
                    tooltip: L10n.menuLockOpen(lang),
                    action: { appState.isLockedOpen.toggle() }
                )
                CrownIconButton(
                    systemImage: "chevron.up",
                    tint: .white.opacity(0.76),
                    tooltip: L10n.actionCollapse(lang),
                    action: { appState.collapse() }
                )
            }
        }
    }
}

private struct CrownIconButton: View {
    let systemImage: String
    let tint: Color
    var isActive: Bool = false
    let tooltip: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isHovered ? .white.opacity(0.96) : tint)
                .frame(width: 22, height: 22)
                .background(
                    Circle()
                        .fill(Color.white.opacity(isHovered ? 0.16 : (isActive ? 0.16 : 0.07)))
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }
}
