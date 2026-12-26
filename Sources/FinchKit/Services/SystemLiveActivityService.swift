import Foundation
import IOKit.ps
import Observation

@MainActor
@Observable
public final class SystemLiveActivityService {
    public var batteryLevel: Int = 100
    public var isCharging: Bool = false
    public var isPluggedIn: Bool = false
    public var onToast: ((IslandToast) -> Void)?

    private var timer: Timer?
    private var hasInitialized = false

    public init() {}

    public func start() {
        refreshBatteryState(emitToast: false)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshBatteryState(emitToast: true) }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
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
        let prevLevel = batteryLevel

        batteryLevel = pct
        isCharging = charging
        isPluggedIn = plugged
        // Native macOS 27 Dynamic Island already presents power/charging HUDs.
        _ = (emitToast, hasInitialized, prevPlugged, prevLevel)
        hasInitialized = true
    }
}
