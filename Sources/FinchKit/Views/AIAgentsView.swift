import AppKit
import SwiftUI

public struct AIAgentsView: View {
    @Bindable public var appState: AppState
    var focusedSessionID: String? = nil
    @State private var selectedSessionID: String?
    @State private var selectedSessionSnapshot: AgentSession?

    public init(appState: AppState) {
        self.appState = appState
        self.focusedSessionID = nil
    }

    init(appState: AppState, focusedSessionID: String?) {
        self.appState = appState
        self.focusedSessionID = focusedSessionID
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var activeSelectedSession: AgentSession? {
        guard let id = selectedSessionID else { return nil }
        return appState.aiAgents.activeSessions.first(where: { $0.id == id }) ?? selectedSessionSnapshot
    }

    public var body: some View {
        VStack(spacing: 8) {
            if let pending = appState.aiAgents.pendingApprovals.first {
                pendingApprovalBanner(pending)
            }

            if let detailSession = activeSelectedSession {
                AgentRunDetailView(
                    session: detailSession,
                    bridge: appState.aiAgents,
                    language: lang,
                    onCopyHook: copyHookCommand,
                    onBack: {
                        selectedSessionID = nil
                        selectedSessionSnapshot = nil
                    }
                )
            } else {
                listContent
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: focusedSessionID, initial: true) { _, newID in
            guard let newID else { return }
            selectedSessionID = newID
            selectedSessionSnapshot = appState.aiAgents.activeSessions.first(where: { $0.id == newID })
        }
    }

    @ViewBuilder
    private var listContent: some View {

            // Header bar with port badge + Advanced toggle
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.aiAgents.isServerRunning ? Color(hex: "#34D399") : Color(hex: "#FB7185"))
                        .frame(width: 6.5, height: 6.5)
                    Text(L10n.localBridgePort(appState.aiAgents.listeningPort, lang: lang))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.68))
                }
                Spacer()
                Button {
                    appState.agentsAdvancedMode.toggle()
                } label: {
                    Text(L10n.advancedModeToggle(appState.agentsAdvancedMode, lang: lang))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(appState.agentsAdvancedMode ? Color(hex: "#38BDF8") : .white.opacity(0.6))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)

                Button {
                    appState.aiAgents.refreshLocalAIProcesses()
                } label: {
                    Text(L10n.settingsRefreshNow(lang))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)

                Button {
                    copyHookCommand()
                } label: {
                    Text(appState.copiedHook ? L10n.agentsCopiedHookBtn(lang) : L10n.agentsCopyHookBtn(lang))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color(hex: "#34D399")))
                }
                .buttonStyle(.plain)
            }

            // Coding Agent Cards (Real running processes, dispatched runs & Hook sessions)
            Group {
                if appState.aiAgents.activeSessions.isEmpty {
                    Text(L10n.agentsEmptyMessage(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .islandCard(cornerRadius: 14, tintOpacity: 0.05)
                } else if appState.aiAgents.activeSessions.count <= 2 {
                    HStack(spacing: 10) {
                        ForEach(appState.aiAgents.activeSessions) { session in
                            sessionCard(session)
                        }
                    }
                } else {
                    GeometryReader { geo in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(appState.aiAgents.activeSessions) { session in
                                    sessionCard(session)
                                        .frame(width: max(210, (geo.size.width - 10) / 2.12), height: geo.size.height)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            // Compact multi-provider usage quota strip (real hook data only)
            if appState.aiAgents.usageProviders.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "link.badge.plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                    Text(L10n.agentsQuotaHint(lang))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        copyHookCommand()
                    } label: {
                        Text(L10n.settingsCopyHook(lang))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color(hex: "#38BDF8").opacity(0.16)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 11)
                .frame(height: 44)
                .islandCard(cornerRadius: 12, tintOpacity: 0.055)
            } else {
                HStack(spacing: 8) {
                    ForEach(appState.aiAgents.usageProviders.prefix(3)) { provider in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(provider.name)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.86))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Int(provider.sessionPercent * 100))%")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color(hex: provider.accentHex))
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.12))
                                    Capsule()
                                        .fill(Color(hex: provider.accentHex))
                                        .frame(width: max(5, geo.size.width * min(1, max(0, provider.sessionPercent))))
                                }
                            }
                            .frame(height: 4.5)
                            Text(L10n.weeklyPercent(Int(provider.weeklyPercent * 100), resetLabel: provider.resetLabel, lang: lang))
                                .font(.system(size: 8.5))
                                .foregroundStyle(.white.opacity(0.45))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .islandCard(cornerRadius: 12, tintOpacity: 0.055)
                    }
                }
                .frame(height: 50)
            }
    }

    private func copyHookCommand() {
        let cmd = """
        curl -s -X POST http://127.0.0.1:\(appState.aiAgents.listeningPort)/api/agent/usage \
          -H 'Content-Type: application/json' \
          -d '{"provider":"Claude Code","sessionPercent":0.35,"weeklyPercent":0.22,"resetLabel":"2h 后重置"}'
        """
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(cmd, forType: .string)
        appState.copiedHook = true
        appState.presentToast(IslandToast(
            title: L10n.agentsBridgeCopiedTitle(lang),
            subtitle: "127.0.0.1:\(appState.aiAgents.listeningPort)",
            iconName: "doc.on.clipboard.fill",
            accentHex: "#34D399",
            duration: 2.0
        ))
    }

    private func sessionCard(_ session: AgentSession) -> some View {
        let statusColor: Color = {
            let lower = session.status.lowercased()
            if lower == "handed_off" { return Color(hex: "#38BDF8") }
            if lower == "failed" || lower == "error" { return Color(hex: "#FB7185") }
            if lower == "cancelled" || lower == "canceled" { return Color(hex: "#FBBF24") }
            return session.isWorking ? Color(hex: "#34D399") : Color(hex: "#94A3B8")
        }()
        return Button {
            selectedSessionSnapshot = session
            selectedSessionID = session.id
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text(session.agent)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let project = session.project {
                        Label(project, systemImage: "folder")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(session.statusLabel(in: lang))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(statusColor.opacity(0.14)))
                    Text(LocalizedText("详情 ›", "詳情 ›", "Details ›", "詳細 ›")(lang))
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.46))
                }

                Text(session.headline)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let step = session.stepLine(in: lang) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Image(systemName: session.isWorking ? "arrow.triangle.2.circlepath" : "checkmark.circle")
                            .font(.system(size: 9, weight: .semibold))
                        Text(step)
                            .lineLimit(2)
                    }
                    .font(.system(size: 10.5))
                    .foregroundStyle(session.isWorking ? Color(hex: "#34D399").opacity(0.9) : .white.opacity(0.5))
                }

                Spacer(minLength: 0)

                if appState.agentsAdvancedMode {
                    HStack {
                        Text(session.processInfo ?? L10n.sessionLabel(session.session, lang: lang))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                        Spacer()
                        if session.tokensUsed > 0 {
                            Text("\(session.tokensUsed / 1000)k tok")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                        }
                    }
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .islandCard(cornerRadius: 15, tintOpacity: 0.065)
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func pendingApprovalBanner(_ req: AgentApprovalRequest) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color(hex: "#FBBF24"))
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.agentRequestTool(req.agent, tool: req.tool, lang: lang))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.white)
                Text(req.command)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(Color(hex: "#FDE68A"))
                    .lineLimit(1)
            }
            Spacer()
            Button {
                appState.aiAgents.decideApproval(id: req.id, approved: false)
            } label: {
                Text(L10n.peekReject(lang))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FDA4AF"))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color(hex: "#FB7185").opacity(0.2)))
            }
            .buttonStyle(.plain)
            Button {
                appState.aiAgents.decideApproval(id: req.id, approved: true)
            } label: {
                Text(L10n.agentsApproveShort(lang))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color(hex: "#34D399")))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .islandCard(cornerRadius: 13, tintOpacity: 0.12)
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color(hex: "#FBBF24").opacity(0.5), lineWidth: 1)
        )
    }
}
