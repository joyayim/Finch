import AppKit
import AVFoundation
import Foundation
import Observation
import UniformTypeIdentifiers

public enum MirrorRingLightMode: String, CaseIterable, Identifiable, Sendable {
    case off = "关闭"
    case natural = "自然白"
    case warm = "暖光"
    case cool = "冷光"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .off: L10n.mirrorOff(lang)
        case .natural: L10n.mirrorNatural(lang)
        case .warm: L10n.mirrorWarm(lang)
        case .cool: L10n.mirrorCool(lang)
        }
    }
}

public struct PrompterDocument: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String

    public init(id: UUID = UUID(), title: String, body: String) {
        self.id = id
        self.title = title
        self.body = body
    }
}

private struct PersistedPrompterState: Codable {
    var documents: [PrompterDocument]
    var selectedDocumentID: UUID
    var fontSize: Double
    var speedMultiplier: Double
}

@MainActor
@Observable
public final class PrompterService {
    public var documents: [PrompterDocument] = [] {
        didSet { saveState() }
    }
    public var selectedDocumentID: UUID
    public var isPlaying: Bool = false
    public var voiceFollowEnabled: Bool = false
    public var scrollSpeed: Double = 36.0
    public var speedMultiplier: Double = 1.0 {
        didSet {
            scrollSpeed = 36.0 * max(0.5, min(2.5, speedMultiplier))
            saveState()
        }
    }
    public var fontSize: Double = 19.0 {
        didSet { saveState() }
    }
    public var scrollOffset: CGFloat = 0.0
    public var micLevel: Double = 0.0
    public var isEditing: Bool = false
    public var voiceStatusText: String = "未开启"
    public var countdownRemaining: Int = 0
    public var useThreeSecondCountdown: Bool = true

    private var timer: Timer?
    private var countdownTask: Task<Void, Never>?
    private var audioEngine: AVAudioEngine?
    private let stateFileURL: URL
    private var isLoadingState = false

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
        self.stateFileURL = baseDir.appendingPathComponent("prompter_scripts.json")

        let starter = PrompterDocument(title: "我的讲稿", body: "")
        self.documents = [starter]
        self.selectedDocumentID = starter.id
        loadState()
    }

    public var currentDocument: PrompterDocument {
        documents.first(where: { $0.id == selectedDocumentID }) ?? documents[0]
    }

    public var scriptText: String {
        get { currentDocument.body }
        set {
            if let idx = documents.firstIndex(where: { $0.id == selectedDocumentID }) {
                documents[idx].body = newValue
            }
        }
    }

    public func selectDocument(id: UUID) {
        guard documents.contains(where: { $0.id == id }) else { return }
        selectedDocumentID = id
        saveState()
        reset()
    }

    public func createNewDocument(title: String? = nil, body: String = "") {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let docTitle = trimmed.isEmpty ? L10n.scriptNumber(documents.count + 1, lang: L10n.currentLanguage) : trimmed
        let doc = PrompterDocument(title: docTitle, body: body)
        documents.append(doc)
        selectedDocumentID = doc.id
        isEditing = body.isEmpty
        saveState()
        reset()
    }

    public func deleteCurrentDocument() {
        guard documents.count > 1 else {
            scriptText = ""
            return
        }
        documents.removeAll { $0.id == selectedDocumentID }
        selectedDocumentID = documents[0].id
        saveState()
        reset()
    }

    public func importFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            return
        }
        if scriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            scriptText = text
        } else {
            let firstLine = text.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespaces) ?? ""
            let title = firstLine.isEmpty ? L10n.prompterClipboardScriptTitle(L10n.currentLanguage) : String(firstLine.prefix(16))
            createNewDocument(title: title, body: text)
        }
        isEditing = false
        reset()
    }

    public func importDocumentFromOpenPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.prompterOpenPanelTitle(L10n.currentLanguage)
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, .utf8PlainText, .text]
        panel.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return }
        let title = url.deletingPathExtension().lastPathComponent
        createNewDocument(title: title, body: content)
        isEditing = false
    }

    public func togglePlay() {
        if isPlaying || countdownRemaining > 0 {
            countdownTask?.cancel()
            countdownTask = nil
            countdownRemaining = 0
            isPlaying = false
            stopScrollTimer()
            return
        }

        if scriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            isEditing = true
            return
        }

        if useThreeSecondCountdown && scrollOffset == 0 && !voiceFollowEnabled {
            countdownTask?.cancel()
            countdownRemaining = 3
            countdownTask = Task { [weak self] in
                for remaining in [3, 2, 1] {
                    guard let self, !Task.isCancelled else { return }
                    self.countdownRemaining = remaining
                    try? await Task.sleep(for: .seconds(1))
                }
                guard let self, !Task.isCancelled else { return }
                self.countdownRemaining = 0
                self.isPlaying = true
                self.startScrollTimer()
            }
        } else {
            isPlaying = true
            startScrollTimer()
        }
    }

    public func reset() {
        countdownTask?.cancel()
        countdownTask = nil
        countdownRemaining = 0
        scrollOffset = 0
        isPlaying = false
        stopScrollTimer()
    }

    public func toggleVoiceFollow() {
        voiceFollowEnabled.toggle()
        if voiceFollowEnabled {
            startVoiceTracking()
            if !isPlaying && !scriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                isPlaying = true
                startScrollTimer()
            }
        } else {
            stopVoiceTracking()
        }
    }

    private func startScrollTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.advanceFrame() }
        }
    }

    private func stopScrollTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func advanceFrame() {
        guard isPlaying && !isEditing else { return }
        let dt = 1.0 / 60.0
        let multiplier: Double
        if voiceFollowEnabled {
            multiplier = micLevel > 0.14 ? min(1.8, max(0.35, micLevel * 2.4)) : 0.05
        } else {
            multiplier = 1.0
        }
        scrollOffset += CGFloat(scrollSpeed * multiplier * dt)
    }

    public func startVoiceTracking() {
        let lang = L10n.currentLanguage
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        if status == .denied || status == .restricted {
            voiceStatusText = L10n.prompterVoiceNoMicPerm(lang)
            return
        }
        if status == .notDetermined {
            voiceStatusText = L10n.prompterVoiceRequesting(lang)
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor in
                    if granted {
                        self?.attachAudioTap()
                    } else {
                        self?.voiceStatusText = L10n.prompterVoiceNoMicPerm(L10n.currentLanguage)
                    }
                }
            }
            return
        }
        attachAudioTap()
    }

    private func attachAudioTap() {
        stopVoiceTracking()
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            voiceStatusText = L10n.prompterVoiceNoMic(L10n.currentLanguage)
            return
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channelData = buffer.floatChannelData?[0] else { return }
            let count = Int(buffer.frameLength)
            guard count > 0 else { return }
            var sum: Float = 0
            for i in 0..<count {
                let sample = channelData[i]
                sum += sample * sample
            }
            let rms = sqrt(sum / Float(count))
            let normalized = min(1.0, max(0.0, Double(rms * 14.0)))
            Task { @MainActor in
                guard let self else { return }
                self.micLevel = self.micLevel * 0.72 + normalized * 0.28
            }
        }
        do {
            try engine.start()
            self.audioEngine = engine
            self.voiceStatusText = L10n.prompterVoiceActive(L10n.currentLanguage)
        } catch {
            self.voiceStatusText = L10n.prompterVoiceError(L10n.currentLanguage)
        }
    }

    public func stopVoiceTracking() {
        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            audioEngine = nil
        }
        micLevel = 0
        if !voiceFollowEnabled {
            voiceStatusText = L10n.prompterVoiceOff(L10n.currentLanguage)
        }
    }

    private func loadState() {
        guard let data = try? Data(contentsOf: stateFileURL),
              let decoded = try? JSONDecoder().decode(PersistedPrompterState.self, from: data),
              !decoded.documents.isEmpty else {
            return
        }
        isLoadingState = true
        documents = decoded.documents
        if documents.contains(where: { $0.id == decoded.selectedDocumentID }) {
            selectedDocumentID = decoded.selectedDocumentID
        } else {
            selectedDocumentID = documents[0].id
        }
        fontSize = decoded.fontSize
        speedMultiplier = decoded.speedMultiplier
        isLoadingState = false
    }

    private func saveState() {
        guard !isLoadingState, !documents.isEmpty else { return }
        let payload = PersistedPrompterState(
            documents: documents,
            selectedDocumentID: selectedDocumentID,
            fontSize: fontSize,
            speedMultiplier: speedMultiplier
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: stateFileURL, options: .atomic)
        }
    }
}

private enum MirrorStatusState: Equatable {
    case idle
    case connecting
    case requesting
    case denied
    case requestDenied
    case unavailable
    case closedPrivacy
    case reconnecting
    case running
    case noFrontCamera
    case failedStart
    case cameraError(String)
    case runtimeError(String)

    func localizedMessage(in lang: ResolvedLanguage) -> String {
        switch self {
        case .idle: L10n.mirrorStatusIdle(lang)
        case .connecting: L10n.mirrorStatusConnecting(lang)
        case .requesting: L10n.mirrorStatusRequesting(lang)
        case .denied: L10n.mirrorStatusDenied(lang)
        case .requestDenied: L10n.mirrorStatusRequestDenied(lang)
        case .unavailable: L10n.mirrorStatusUnavailable(lang)
        case .closedPrivacy: L10n.mirrorStatusClosedPrivacy(lang)
        case .reconnecting: L10n.mirrorStatusReconnecting(lang)
        case .running: L10n.mirrorStatusRunning(lang)
        case .noFrontCamera: L10n.mirrorStatusNoFront(lang)
        case .failedStart: L10n.mirrorStatusFailedStart(lang)
        case .cameraError(let detail): L10n.mirrorCameraError(detail, lang: lang)
        case .runtimeError(let detail): L10n.mirrorRuntimeError(detail, lang: lang)
        }
    }
}

@MainActor
@Observable
public final class MirrorCameraService {
    public var ringLightMode: MirrorRingLightMode = .natural
    public var isRunning: Bool = false
    public var hasRuntimeError: Bool = false
    private var statusState: MirrorStatusState = .idle
    public var statusMessage: String {
        statusState.localizedMessage(in: L10n.currentLanguage)
    }
    public var permissionGranted: Bool = false

    public let session = AVCaptureSession()
    public let previewLayer: AVCaptureVideoPreviewLayer

    private let sessionQueue = DispatchQueue(label: "com.finch.mirror-camera")
    private var isRequestingPermission = false
    private var runtimeErrorObserver: NSObjectProtocol?

    public init() {
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        self.previewLayer = layer

        self.runtimeErrorObserver = NotificationCenter.default.addObserver(
            forName: AVCaptureSession.runtimeErrorNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let err = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError
            let reason = err.map { "\($0.localizedDescription) (\($0.code))" } ?? "Unknown"
            Task { @MainActor in
                guard let self else { return }
                self.hasRuntimeError = true
                self.isRunning = false
                self.statusState = .runtimeError(reason)
            }
        }
    }

    /// Testable idempotent helper guaranteeing at most one video input is attached to `session`.
    @discardableResult
    public nonisolated static func ensureSingleVideoInput(
        on session: AVCaptureSession,
        inputFactory: () throws -> AVCaptureInput?
    ) rethrows -> Int {
        guard session.inputs.isEmpty else { return session.inputs.count }
        if let input = try inputFactory(), session.inputs.isEmpty, session.canAddInput(input) {
            session.addInput(input)
        }
        return session.inputs.count
    }

    public func start() {
        let auth = AVCaptureDevice.authorizationStatus(for: .video)
        switch auth {
        case .authorized:
            permissionGranted = true
            hasRuntimeError = false
            statusState = .connecting
            configureAndStart()
        case .notDetermined:
            guard !isRequestingPermission else { return }
            isRequestingPermission = true
            statusState = .requesting
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    self.isRequestingPermission = false
                    self.permissionGranted = granted
                    if granted {
                        self.hasRuntimeError = false
                        self.statusState = .connecting
                        self.configureAndStart()
                    } else {
                        self.statusState = .requestDenied
                    }
                }
            }
        case .denied, .restricted:
            permissionGranted = false
            hasRuntimeError = false
            statusState = .denied
        @unknown default:
            permissionGranted = false
            hasRuntimeError = true
            statusState = .unavailable
        }
    }

    public func stop() {
        let capSession = self.session
        // Always enqueue unconditionally so a quick tab switch before `isRunning` flips true still stops the camera.
        sessionQueue.async {
            if capSession.isRunning {
                capSession.stopRunning()
            }
        }
        isRunning = false
        statusState = .closedPrivacy
    }

    public func resetAndRestart() {
        hasRuntimeError = false
        isRunning = false
        statusState = .reconnecting
        let capSession = self.session
        sessionQueue.async { [weak self] in
            if capSession.isRunning {
                capSession.stopRunning()
            }
            capSession.beginConfiguration()
            for input in capSession.inputs {
                capSession.removeInput(input)
            }
            capSession.commitConfiguration()
            Task { @MainActor in
                self?.start()
            }
        }
    }

    public func openSystemCameraSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    private func configureAndStart() {
        let capSession = self.session
        sessionQueue.async { [weak self] in
            if capSession.inputs.isEmpty {
                capSession.beginConfiguration()
                if capSession.canSetSessionPreset(.hd1280x720) {
                    capSession.sessionPreset = .hd1280x720
                } else if capSession.canSetSessionPreset(.high) {
                    capSession.sessionPreset = .high
                }

                // Prefer built-in wide angle camera (avoid Desk View virtual camera)
                let builtIn = AVCaptureDevice.DiscoverySession(
                    deviceTypes: [.builtInWideAngleCamera],
                    mediaType: .video,
                    position: .unspecified
                ).devices.first
                let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
                    ?? builtIn
                    ?? AVCaptureDevice.default(for: .video)

                var captureErrorMessage: String?
                let count = Self.ensureSingleVideoInput(on: capSession) {
                    guard let device else { return nil }
                    do {
                        return try AVCaptureDeviceInput(device: device)
                    } catch {
                        captureErrorMessage = error.localizedDescription
                        return nil
                    }
                }
                capSession.commitConfiguration()

                if count == 0 {
                    let errState: MirrorStatusState = captureErrorMessage.map { .cameraError($0) } ?? .noFrontCamera
                    Task { @MainActor in
                        guard let self else { return }
                        self.hasRuntimeError = true
                        self.isRunning = false
                        self.statusState = errState
                    }
                    return
                }
            }

            if !capSession.isRunning {
                capSession.startRunning()
            }

            let running = capSession.isRunning
            let inputCount = capSession.inputs.count
            Task { @MainActor in
                guard let self else { return }
                if let conn = self.previewLayer.connection, conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = true
                }
                self.hasRuntimeError = !running || inputCount != 1
                self.isRunning = running && inputCount == 1
                self.statusState = self.isRunning ? .running : .failedStart
            }
        }
    }
}
