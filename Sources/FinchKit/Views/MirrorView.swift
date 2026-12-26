import AppKit
import AVFoundation
import SwiftUI

private struct CameraPreviewRepresentable: NSViewRepresentable {
    let previewLayer: AVCaptureVideoPreviewLayer

    func makeNSView(context: Context) -> CameraLayerHostView {
        let view = CameraLayerHostView()
        view.wantsLayer = true
        view.attach(previewLayer: previewLayer)
        return view
    }

    func updateNSView(_ nsView: CameraLayerHostView, context: Context) {
        nsView.attach(previewLayer: previewLayer)
        nsView.syncPreviewLayout()
    }

    final class CameraLayerHostView: NSView {
        weak var previewLayer: AVCaptureVideoPreviewLayer?

        func attach(previewLayer: AVCaptureVideoPreviewLayer) {
            if self.previewLayer !== previewLayer || previewLayer.superlayer !== self.layer {
                previewLayer.removeFromSuperlayer()
                previewLayer.videoGravity = .resizeAspectFill
                previewLayer.transform = CATransform3DIdentity
                previewLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
                self.layer?.addSublayer(previewLayer)
                self.previewLayer = previewLayer
            }
            syncPreviewLayout()
        }

        func syncPreviewLayout() {
            guard let preview = previewLayer else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            preview.transform = CATransform3DIdentity
            preview.frame = bounds
            if let conn = preview.connection, conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = true
            }
            CATransaction.commit()
        }

        override func layout() {
            super.layout()
            syncPreviewLayout()
        }
    }
}

public struct MirrorView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var ringColor: Color {
        switch appState.mirror.ringLightMode {
        case .off: .clear
        case .natural: Color.white.opacity(0.92)
        case .warm: Color(hex: "#FDE68A").opacity(0.95)
        case .cool: Color(hex: "#BAE6FD").opacity(0.95)
        }
    }

    public var body: some View {
        VStack(spacing: 10) {
            ZStack {
                if appState.mirror.permissionGranted && !appState.mirror.hasRuntimeError {
                    CameraPreviewRepresentable(previewLayer: appState.mirror.previewLayer)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    if !appState.mirror.isRunning {
                        VStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                            Text(appState.mirror.statusMessage)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.84))
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.65)))
                    }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: appState.mirror.hasRuntimeError ? "video.slash.fill" : "camera.aperture")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(.white.opacity(0.75))
                        Text(appState.mirror.statusMessage)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        HStack(spacing: 10) {
                            Button {
                                appState.mirror.resetAndRestart()
                            } label: {
                                Text(L10n.mirrorReconnect(lang))
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 34)
                                    .background(Capsule().fill(Color.white))
                            }
                            .buttonStyle(.plain)

                            Button {
                                appState.mirror.openSystemCameraSettings()
                            } label: {
                                Text(L10n.mirrorOpenPermissions(lang))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 34)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                // PROLED Ring Light frame
                if appState.mirror.ringLightMode != .off {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(ringColor, lineWidth: 6)
                        .shadow(color: ringColor.opacity(0.65), radius: 14)
                        .allowsHitTesting(false)
                }

                // Framing subtle eye-level badge
                VStack {
                    Spacer()
                    HStack {
                        Label(L10n.mirrorPrivacyBadge(lang), systemImage: "lock.shield.fill")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.86))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.50)))
                        Spacer()
                    }
                    .padding(10)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 196)

            // Bottom ring light + next meeting shortcut
            HStack(spacing: 8) {
                Text(L10n.mirrorRingLight(lang))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))

                ForEach(MirrorRingLightMode.allCases) { mode in
                    let selected = appState.mirror.ringLightMode == mode
                    Button {
                        appState.mirror.ringLightMode = mode
                    } label: {
                        Text(mode.localizedTitle(in: lang))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(selected ? .black : .white.opacity(0.85))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(Capsule().fill(selected ? Color.white : Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if let next = appState.calendar.nextMeeting, let link = next.meetingLink {
                    Button {
                        appState.calendar.joinMeeting(next)
                    } label: {
                        Label(L10n.joinWithPlatform(link.platform, lang: lang), systemImage: "video.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(Capsule().fill(Color(hex: link.accentHex)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityDirectTouch(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDisappear {
            appState.mirror.stop()
        }
    }
}
