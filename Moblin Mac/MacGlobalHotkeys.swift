import Foundation

@MainActor
@objc(MacGlobalHotkeysDelegate) protocol MacGlobalHotkeysDelegate: NSObjectProtocol {
    func macGlobalHotkey(key: String, pressed: Bool)
}

@MainActor
@objc(MacGlobalHotkeys) protocol MacGlobalHotkeys: NSObjectProtocol {
    func start(delegate: MacGlobalHotkeysDelegate)
    func update(keys: [String], control: Bool, option: Bool, shift: Bool, command: Bool)
    func stop()
}
