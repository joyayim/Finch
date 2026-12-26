import SwiftUI

public struct PrompterView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    public var body: some View {
        @Bindable var prompter = appState.prompter
        return VStack(spacing: 10) {
            // Top bar: Script dropdown + Scroll|Voice white-pill switcher + blue/purple Lock button
            HStack(spacing: 8) {
                Menu {
                    ForEach(prompter.documents) { doc in
                        Button(doc.title) {
                            prompter.selectDocument(id: doc.id)
                        }
                    }
                    Divider()
                    Button(L10n.prompterNewScript(lang)) {
                        prompter.createNewDocument()
                    }
                    Button(L10n.prompterImportFile(lang)) {
                        prompter.importDocumentFromOpenPanel()
                    }
                    Button(L10n.prompterImportClipboard(lang)) {
                        prompter.importFromClipboard()
                    }
                    Divider()
                    Button(prompter.isEditing ? L10n.prompterFinishEdit(lang) : L10n.prompterEditCurrent(lang)) {
                        prompter.isEditing.toggle()
                    }
                    Button(L10n.prompterDeleteScript(lang), role: .destructive) {
                        prompter.deleteCurrentDocument()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(prompter.currentDocument.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(Capsule().fill(Color.white.opacity(0.10)))
                }
                .menuStyle(.borderlessButton)

                Button {
                    prompter.isEditing.toggle()
                } label: {
                    Text(prompter.isEditing ? L10n.prompterDone(lang) : L10n.prompterEdit(lang))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)

                Spacer()

                // Segmented Scroll | Voice switcher (active pill is solid white)
                HStack(spacing: 2) {
                    Button {
                        if prompter.voiceFollowEnabled { prompter.toggleVoiceFollow() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "text.alignleft")
                            Text(L10n.prompterScrollMode(lang))
                        }
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(!prompter.voiceFollowEnabled ? .black : .white.opacity(0.7))
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Capsule().fill(!prompter.voiceFollowEnabled ? Color.white : Color.clear))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if !prompter.voiceFollowEnabled { prompter.toggleVoiceFollow() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "waveform")
                            Text(L10n.prompterVoiceMode(lang))
                        }
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(prompter.voiceFollowEnabled ? .black : .white.opacity(0.7))
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Capsule().fill(prompter.voiceFollowEnabled ? Color.white : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
                .padding(2)
                .background(Capsule().fill(Color.white.opacity(0.10)))

                // Blue/purple circular Lock button pinning prompter open while presenting
                Button {
                    appState.isLockedOpen.toggle()
                    appState.triggerHaptic(.alignment)
                } label: {
                    Image(systemName: appState.isLockedOpen ? "lock.fill" : "lock.open.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(
                            Circle().fill(
                                appState.isLockedOpen
                                    ? LinearGradient(colors: [Color(hex: "#6366F1"), Color(hex: "#8B5CF6")], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                        )
                }
                .buttonStyle(.plain)
                .help(appState.isLockedOpen ? L10n.prompterLockHelpLocked(lang) : L10n.prompterLockHelpUnlocked(lang))
            }

            // Center fade-masked script viewport with optional 3-second countdown
            ZStack {
                if prompter.isEditing {
                    TextEditor(text: $prompter.scriptText)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                } else if prompter.scriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(spacing: 10) {
                        Text(L10n.prompterEmptyTitle(lang))
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                        Text(L10n.prompterEmptySubtitle(lang))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                        HStack(spacing: 8) {
                            Button {
                                prompter.isEditing = true
                            } label: {
                                Text(L10n.prompterStartWriting(lang))
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 14)
                                    .frame(height: 28)
                                    .background(Capsule().fill(Color.white))
                            }
                            .buttonStyle(.plain)
                            Button {
                                prompter.importFromClipboard()
                            } label: {
                                Text(L10n.prompterImportClipboard(lang))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .padding(.horizontal, 12)
                                    .frame(height: 28)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        Text(prompter.scriptText)
                            .font(.system(size: prompter.fontSize, weight: .semibold))
                            .lineSpacing(6)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.95))
                            .frame(maxWidth: 500)
                            .padding(.horizontal, 20)
                            .padding(.top, 30)
                            .padding(.bottom, 140)
                            .offset(y: -prompter.scrollOffset)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.20),
                                .init(color: .black, location: 0.80),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    if prompter.countdownRemaining > 0 {
                        Text("\(prompter.countdownRemaining)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .shadow(color: Color(hex: "#6366F1").opacity(0.9), radius: 18)
                    } else if !prompter.isPlaying && prompter.scrollOffset == 0 && !prompter.voiceFollowEnabled {
                        VStack(spacing: 3) {
                            Spacer()
                            Text(L10n.prompterCountdownHint(lang))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                                .padding(.bottom, 6)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .islandCard(cornerRadius: 16, tintOpacity: 0.055)

            // Bottom control bar: Reset + Start/Listening + speed stepper + font stepper
            HStack(spacing: 8) {
                Button { prompter.reset() } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)

                Button { prompter.togglePlay() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: prompter.voiceFollowEnabled ? "mic.fill" : (prompter.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.system(size: 11, weight: .bold))
                        Text(prompter.voiceFollowEnabled ? L10n.prompterListening(lang) : (prompter.isPlaying ? L10n.peekPause(lang) : L10n.prompterStart(lang)))
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 13)
                    .frame(height: 30)
                    .background(Capsule().fill(prompter.voiceFollowEnabled ? Color(hex: "#FBBF24") : Color.white))
                }
                .buttonStyle(.plain)

                if prompter.voiceFollowEnabled {
                    Capsule()
                        .fill(Color(hex: "#FBBF24"))
                        .frame(width: max(8, 36 * prompter.micLevel), height: 6)
                }

                Spacer()

                // Speed multiplier stepper (- ⏱ 1.0x +)
                HStack(spacing: 6) {
                    Button { prompter.speedMultiplier = max(0.5, prompter.speedMultiplier - 0.25) } label: {
                        Image(systemName: "minus").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    }.buttonStyle(.plain)
                    Image(systemName: "timer").font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                    Text(String(format: "%.1fx", prompter.speedMultiplier))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                    Button { prompter.speedMultiplier = min(2.5, prompter.speedMultiplier + 0.25) } label: {
                        Image(systemName: "plus").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Capsule().fill(Color.white.opacity(0.09)))

                // Font size stepper (AA -/+)
                HStack(spacing: 6) {
                    Button { prompter.fontSize = max(14, prompter.fontSize - 2) } label: {
                        Image(systemName: "minus").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    }.buttonStyle(.plain)
                    Text("AA")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white)
                    Button { prompter.fontSize = min(28, prompter.fontSize + 2) } label: {
                        Image(systemName: "plus").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Capsule().fill(Color.white.opacity(0.09)))
            }
            .accessibilityDirectTouch(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
