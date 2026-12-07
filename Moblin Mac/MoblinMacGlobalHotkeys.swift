import AppKit
import Carbon

@MainActor
@objc(MoblinMacGlobalHotkeys)
final class MoblinMacGlobalHotkeys: NSObject, MacGlobalHotkeys {
    private weak var delegate: MacGlobalHotkeysDelegate?
    private var eventHandler: EventHandlerRef?
    private var hotKeys: [EventHotKeyRef] = []
    private var keys: [String] = []

    func start(delegate: MacGlobalHotkeysDelegate) {
        self.delegate = delegate
        let eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, userData in
            guard let event, let userData else {
                return OSStatus(eventNotHandledErr)
            }
            var hotKeyId = EventHotKeyID()
            let status = GetEventParameter(event,
                                           EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID),
                                           nil,
                                           MemoryLayout<EventHotKeyID>.size,
                                           nil,
                                           &hotKeyId)
            guard status == noErr else {
                return status
            }
            let index = Int(hotKeyId.id)
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let hotkeys = Unmanaged<MoblinMacGlobalHotkeys>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                hotkeys.handleHotKey(index: index, pressed: pressed)
            }
            return noErr
        }, eventTypes.count, eventTypes, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
    }

    func update(keys: [String], control: Bool, option: Bool, shift: Bool, command: Bool) {
        unregister()
        var modifiers = 0
        if control {
            modifiers |= controlKey
        }
        if option {
            modifiers |= optionKey
        }
        if shift {
            modifiers |= shiftKey
        }
        if command {
            modifiers |= cmdKey
        }
        let keyCodes = makeKeyCodes()
        self.keys = keys
        for (index, key) in keys.enumerated() {
            guard let keyCode = keyCodes[key.lowercased()] else {
                continue
            }
            var hotKey: EventHotKeyRef?
            RegisterEventHotKey(keyCode,
                                UInt32(modifiers),
                                EventHotKeyID(signature: 0x6D62_6C6E, id: UInt32(index)),
                                GetEventDispatcherTarget(),
                                0,
                                &hotKey)
            if let hotKey {
                hotKeys.append(hotKey)
            }
        }
    }

    func stop() {
        unregister()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
        eventHandler = nil
        delegate = nil
    }

    private func unregister() {
        for hotKey in hotKeys {
            UnregisterEventHotKey(hotKey)
        }
        hotKeys.removeAll()
        keys.removeAll()
    }

    private func handleHotKey(index: Int, pressed: Bool) {
        guard index < keys.count else {
            return
        }
        delegate?.macGlobalHotkey(key: keys[index], pressed: pressed)
    }
}

private func makeKeyCodes() -> [String: UInt32] {
    guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
          let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
    else {
        return [:]
    }
    let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
    var keyCodes: [String: UInt32] = [:]
    layoutData.withUnsafeBytes { buffer in
        guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
            return
        }
        for keyCode in UInt16(0) ..< 128 {
            var deadKeyState: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(layout,
                                        keyCode,
                                        UInt16(kUCKeyActionDown),
                                        0,
                                        UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                        &deadKeyState,
                                        characters.count,
                                        &length,
                                        &characters)
            guard status == noErr, length > 0 else {
                continue
            }
            let character = String(utf16CodeUnits: characters, count: length)
            if keyCodes[character] == nil {
                keyCodes[character] = UInt32(keyCode)
            }
        }
    }
    return keyCodes
}
