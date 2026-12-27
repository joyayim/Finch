import AppKit
import Darwin
import Foundation
import Observation

@MainActor
@Observable
public final class SystemTelemetryService {
    public var cpuPercent: Int = 0
    public var memoryPercent: Int = 0
    public var cpuHistory: [Double] = []
    public var memoryHistory: [Double] = []

    public var outputVolume: Double = 0.5
    public var playerVolume: Double = 1.0
    public var activeAudioAppName: String = L10n.finchMediaVolume(L10n.currentLanguage)
    public var mediaSourcePreference: MediaSourcePreference = .system
    public var alertVolume: Double = 0.8
    public var isMuted: Bool = false

    private var detectedAudioApp: String?
    private var timer: Timer?
    private var tickCounter: Int = 0
    private var prevUser: UInt32 = 0
    private var prevSystem: UInt32 = 0
    private var prevIdle: UInt32 = 0
    private var prevNice: UInt32 = 0
    private var hasBaselineCPU = false
    private var volumeSetTask: Task<Void, Never>?
    private var playerVolumeSetTask: Task<Void, Never>?
    private var alertVolumeSetTask: Task<Void, Never>?

    public init() {
        refreshSystemStats(seedIfEmpty: true)
    }

    public func start() {
        refreshSystemStats(seedIfEmpty: true)
        refreshSystemVolume()
        tickCounter = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.tickCounter += 1
                self.refreshSystemStats(seedIfEmpty: false)
                if self.tickCounter % 2 == 0 {
                    self.refreshSystemVolume()
                }
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        volumeSetTask?.cancel()
        volumeSetTask = nil
        playerVolumeSetTask?.cancel()
        playerVolumeSetTask = nil
        alertVolumeSetTask?.cancel()
        alertVolumeSetTask = nil
    }

    public func setOutputVolume(_ value: Double) {
        let clamped = min(1.0, max(0.0, value))
        outputVolume = clamped
        isMuted = clamped <= 0.001
        let intVol = Int((clamped * 100.0).rounded())
        volumeSetTask?.cancel()
        volumeSetTask = Task.detached {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            Self.runOsascript("set volume output volume \(intVol)")
        }
    }

    public func refreshLanguage() {
        let lang = L10n.currentLanguage
        if let app = detectedAudioApp {
            activeAudioAppName = L10n.audioAppVolume(app, lang: lang)
        } else {
            activeAudioAppName = L10n.finchMediaVolume(lang)
        }
    }

    public func setPlayerVolume(_ value: Double) {
        let clamped = min(1.0, max(0.0, value))
        playerVolume = clamped
        let intVol = Int((clamped * 100.0).rounded())
        let targetApp = preferredRunningAudioApp()

        playerVolumeSetTask?.cancel()
        if let targetApp {
            playerVolumeSetTask = Task.detached {
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                Self.runOsascript("tell application \"\(targetApp)\" to set sound volume to \(intVol)")
            }
        } else {
            setOutputVolume(clamped)
        }
    }

    public func setAlertVolume(_ value: Double) {
        let clamped = min(1.0, max(0.0, value))
        alertVolume = clamped
        let intVol = Int((clamped * 100.0).rounded())
        alertVolumeSetTask?.cancel()
        alertVolumeSetTask = Task.detached {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            Self.runOsascript("set volume alert volume \(intVol)")
        }
    }

    public func toggleMute() {
        isMuted.toggle()
        let muted = isMuted
        Task.detached {
            Self.runOsascript("set volume output muted \(muted ? "true" : "false")")
        }
    }

    private func preferredRunningAudioApp() -> String? {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        switch mediaSourcePreference {
        case .spotify:
            return running.contains("com.spotify.client") ? "Spotify" : nil
        case .appleMusic:
            return running.contains("com.apple.Music") ? "Music" : nil
        case .system:
            if running.contains("com.spotify.client") { return "Spotify" }
            if running.contains("com.apple.Music") { return "Music" }
            return nil
        }
    }

    public func refreshSystemVolume() {
        let targetApp = preferredRunningAudioApp()

        Task.detached { [weak self] in
            let sysOut = Self.runOsascript("get volume settings")
            var outVol: Double?
            var alertVol: Double?
            var muted: Bool?
            if let sysOut {
                for segment in sysOut.components(separatedBy: ",") {
                    let pair = segment.components(separatedBy: ":")
                    guard pair.count == 2 else { continue }
                    let key = pair[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let val = pair[1].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if key == "output volume", let n = Int(val) {
                        outVol = min(1.0, max(0.0, Double(n) / 100.0))
                    } else if key == "alert volume", let n = Int(val) {
                        alertVol = min(1.0, max(0.0, Double(n) / 100.0))
                    } else if key == "output muted" {
                        muted = (val == "true")
                    }
                }
            }

            var mediaVol: Double?
            if let targetApp,
               let raw = Self.runOsascript("tell application \"\(targetApp)\" to get sound volume"),
               let n = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
                mediaVol = min(1.0, max(0.0, Double(n) / 100.0))
            }

            await MainActor.run {
                guard let self else { return }
                if let outVol { self.outputVolume = outVol }
                if let alertVol { self.alertVolume = alertVol }
                if let muted { self.isMuted = muted }
                if let targetApp, let mediaVol {
                    self.detectedAudioApp = targetApp
                    self.activeAudioAppName = L10n.audioAppVolume(targetApp, lang: L10n.currentLanguage)
                    self.playerVolume = mediaVol
                } else {
                    self.detectedAudioApp = nil
                    self.activeAudioAppName = L10n.finchMediaVolume(L10n.currentLanguage)
                    if let outVol { self.playerVolume = outVol }
                }
            }
        }
    }

    private func refreshSystemStats(seedIfEmpty: Bool) {
        if let cpu = readCPULoadFraction() {
            let clamped = min(1.0, max(0.02, cpu))
            let pct = Int((cpu * 100.0).rounded())
            cpuPercent = min(100, max(1, pct))
            if seedIfEmpty && cpuHistory.isEmpty {
                cpuHistory = Array(repeating: clamped, count: 12)
            } else {
                cpuHistory.append(clamped)
                if cpuHistory.count > 16 { cpuHistory.removeFirst() }
            }
        }

        let mem = min(1.0, max(0.05, readMemoryPressureFraction()))
        memoryPercent = Int((mem * 100.0).rounded())
        if seedIfEmpty && memoryHistory.isEmpty {
            memoryHistory = Array(repeating: mem, count: 12)
        } else {
            memoryHistory.append(mem)
            if memoryHistory.count > 16 { memoryHistory.removeFirst() }
        }
    }

    private func readCPULoadFraction() -> Double? {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let user = info.cpu_ticks.0
        let sys = info.cpu_ticks.1
        let idle = info.cpu_ticks.2
        let nice = info.cpu_ticks.3

        defer {
            prevUser = user
            prevSystem = sys
            prevIdle = idle
            prevNice = nice
            hasBaselineCPU = true
        }

        guard hasBaselineCPU else {
            let total = Double(user &+ sys &+ idle &+ nice)
            guard total > 0 else { return 0.1 }
            return Double(user &+ sys &+ nice) / total
        }

        let dUser = Double(user &- prevUser)
        let dSys = Double(sys &- prevSystem)
        let dIdle = Double(idle &- prevIdle)
        let dNice = Double(nice &- prevNice)
        let dTotal = dUser + dSys + dIdle + dNice
        guard dTotal > 0 else { return Double(cpuPercent) / 100.0 }
        return (dUser + dSys + dNice) / dTotal
    }

    private func readMemoryPressureFraction() -> Double {
        let totalMem = Double(ProcessInfo.processInfo.physicalMemory)
        guard totalMem > 0 else { return 0.5 }

        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0.5 }
        let pageSize = Double(sysconf(_SC_PAGESIZE))
        let active = Double(vmStats.active_count) * pageSize
        let wired = Double(vmStats.wire_count) * pageSize
        let compressed = Double(vmStats.compressor_page_count) * pageSize
        return min(1.0, max(0.05, (active + wired + compressed) / totalMem))
    }

    @discardableResult
    private nonisolated static func runOsascript(_ script: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}
