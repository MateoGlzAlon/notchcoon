import Carbon.HIToolbox

/// Keys that open and close the panel from any app.
nonisolated enum Shortcut: String, CaseIterable {
    case off, controlOptionN, controlOptionCommandN, optionSpace

    var name: String {
        switch self {
        case .off: "Off"
        case .controlOptionN: "⌃⌥N"
        case .controlOptionCommandN: "⌃⌥⌘N"
        case .optionSpace: "⌥Space"
        }
    }

    fileprivate var keys: (code: Int, modifiers: Int)? {
        switch self {
        case .off: nil
        case .controlOptionN: (kVK_ANSI_N, controlKey | optionKey)
        case .controlOptionCommandN: (kVK_ANSI_N, controlKey | optionKey | cmdKey)
        case .optionSpace: (kVK_Space, optionKey)
        }
    }
}

/// Carbon, because it is the only way to get a global shortcut without the Accessibility permission.
final class HotKey {
    private let onPress: () -> Void
    private var key: EventHotKeyRef?

    /// Lives as long as the app: the handler is never removed.
    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, hotKey in
            // Carbon calls it on the main thread.
            MainActor.assumeIsolated { Unmanaged<HotKey>.fromOpaque(hotKey!).takeUnretainedValue().onPress() }
            return noErr
        }, 1, &event, Unmanaged.passRetained(self).toOpaque(), nil)
    }

    /// False when macOS refuses the keys.
    @discardableResult
    func use(_ shortcut: Shortcut) -> Bool {
        if let key { UnregisterEventHotKey(key) }
        key = nil
        guard let keys = shortcut.keys else { return true }
        return RegisterEventHotKey(UInt32(keys.code), UInt32(keys.modifiers), EventHotKeyID(signature: 0x4E54_4348, id: 1),
                                   GetApplicationEventTarget(), 0, &key) == noErr
    }
}
