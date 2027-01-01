import Carbon.HIToolbox

/// Registers a single global shortcut through the system without monitoring other keystrokes.
@MainActor
final class LauncherHotKey {
    private static let identifier = EventHotKeyID(signature: 0x466E6368, id: 1) // Fnch
    private let action: () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var isRegistered: Bool { hotKey != nil }

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func register() {
        guard hotKey == nil, handler == nil, let target = GetApplicationEventTarget() else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var received = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &received)
            guard result == noErr else { return OSStatus(eventNotHandledErr) }
            // The application event target dispatches its events on the main thread.
            return MainActor.assumeIsolated {
                guard received.signature == LauncherHotKey.identifier.signature,
                      received.id == LauncherHotKey.identifier.id else { return OSStatus(eventNotHandledErr) }
                Unmanaged<LauncherHotKey>.fromOpaque(context).takeUnretainedValue().action()
                return OSStatus(noErr)
            }
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return }

        if RegisterEventHotKey(UInt32(kVK_Space), UInt32(cmdKey | shiftKey), Self.identifier, target, 0, &hotKey) != noErr {
            unregister()
        }
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
    }
}
