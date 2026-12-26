import CoreAudio
import Foundation
import IOKit.ps
import Observation

@MainActor
@Observable
public final class SystemLiveActivityService {
    public var batteryLevel: Int = 100
    public var isCharging: Bool = false
    public var isPluggedIn: Bool = false
    public var isSystemAudioOutputActive: Bool = false
    public var isSystemAudioInputActive: Bool = false
    public var recentlyChangedPowerState: Bool = false
    public var onToast: ((IslandToast) -> Void)?
    public var onActivityChanged: (() -> Void)?

    private var timer: Timer?
    private var audioTimer: Timer?
    private var outputStopTask: Task<Void, Never>?
    private var powerClearTask: Task<Void, Never>?
    private var hasInitialized = false

    public init() {}

    public func start() {
        refreshBatteryState(emitToast: false)
        refreshAudioActivity()

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshBatteryState(emitToast: true) }
        }

        audioTimer?.invalidate()
        audioTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshAudioActivity() }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        audioTimer?.invalidate()
        audioTimer = nil
        outputStopTask?.cancel()
        outputStopTask = nil
        powerClearTask?.cancel()
        powerClearTask = nil
    }

    public nonisolated static func isDefaultAudioDeviceRunning(input: Bool) -> Bool {
        var defaultDev = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &defaultDev) == noErr,
              defaultDev != kAudioObjectUnknown else {
            return false
        }
        var running: UInt32 = 0
        var runSize = UInt32(MemoryLayout<UInt32>.size)
        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(defaultDev, &runAddr, 0, nil, &runSize, &running) == noErr else {
            return false
        }
        return running != 0
    }

    public func refreshAudioActivity() {
        let outputRunning = Self.isDefaultAudioDeviceRunning(input: false)
        let inputRunning = Self.isDefaultAudioDeviceRunning(input: true)

        var changed = false

        if outputRunning {
            outputStopTask?.cancel()
            outputStopTask = nil
            if !isSystemAudioOutputActive {
                isSystemAudioOutputActive = true
                changed = true
            }
        } else if isSystemAudioOutputActive && outputStopTask == nil {
            // Hold-off debounce (1.4s) so brief gaps between tracks don't jitter the wings
            outputStopTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(1400))
                guard let self, !Task.isCancelled else { return }
                self.outputStopTask = nil
                if !Self.isDefaultAudioDeviceRunning(input: false) && self.isSystemAudioOutputActive {
                    self.isSystemAudioOutputActive = false
                    self.onActivityChanged?()
                }
            }
        }

        if isSystemAudioInputActive != inputRunning {
            isSystemAudioInputActive = inputRunning
            changed = true
        }

        if changed {
            onActivityChanged?()
        }
    }

    public func refreshBatteryState(emitToast: Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              let first = sources.first,
              let info = IOPSGetPowerSourceDescription(blob, first)?.takeUnretainedValue() as? [String: Any] else {
            return
        }

        let current = info[kIOPSCurrentCapacityKey] as? Int ?? 100
        let maxCap = max(1, info[kIOPSMaxCapacityKey] as? Int ?? 100)
        let pct = min(100, max(0, Int((Double(current) / Double(maxCap)) * 100.0)))
        let charging = (info[kIOPSIsChargingKey] as? Bool) ?? false
        let powerState = (info[kIOPSPowerSourceStateKey] as? String) ?? ""
        let plugged = (powerState == kIOPSACPowerValue)

        let prevPlugged = isPluggedIn
        batteryLevel = pct
        isCharging = charging
        isPluggedIn = plugged

        if hasInitialized && emitToast && prevPlugged != plugged {
            recentlyChangedPowerState = true
            onActivityChanged?()
            powerClearTask?.cancel()
            powerClearTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(4.0))
                guard let self, !Task.isCancelled else { return }
                self.recentlyChangedPowerState = false
                self.onActivityChanged?()
            }
        }
        hasInitialized = true
    }
}
