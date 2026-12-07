import Foundation

#if targetEnvironment(macCatalyst)

extension Model: MacGlobalHotkeysDelegate {
    func setupMacGlobalHotkeys() {
        guard let url = Bundle.main.builtInPlugInsURL?.appendingPathComponent("MoblinMac.bundle"),
              let bundle = Bundle(url: url),
              bundle.load(),
              let globalHotkeysClass = bundle.classNamed("MoblinMacGlobalHotkeys") as? NSObject.Type,
              let globalHotkeys = globalHotkeysClass.init() as? MacGlobalHotkeys
        else {
            logger.info("mac-global-hotkeys: Failed to load helper bundle")
            return
        }
        macGlobalHotkeys = globalHotkeys
        globalHotkeys.start(delegate: self)
        updateMacGlobalHotkeys()
    }

    func updateMacGlobalHotkeys() {
        let keyboard = database.keyboard
        var keys: [String] = []
        if keyboard.globalControl || keyboard.globalOption || keyboard.globalCommand {
            keys = keyboard.keys.filter { $0.global && !$0.key.isEmpty }.map(\.key)
        }
        macGlobalHotkeys?.update(keys: keys,
                                 control: keyboard.globalControl,
                                 option: keyboard.globalOption,
                                 shift: keyboard.globalShift,
                                 command: keyboard.globalCommand)
    }

    func stopMacGlobalHotkeys() {
        macGlobalHotkeys?.stop()
        macGlobalHotkeys = nil
    }

    func macGlobalHotkey(key: String, pressed: Bool) {
        guard let keyboardKey = database.keyboard.keys.first(where: { $0.global && $0.key == key }) else {
            return
        }
        handleControllerFunction(buttonId: "kb:\(keyboardKey.key)",
                                 function: keyboardKey.function,
                                 functionData: keyboardKey.functionData,
                                 pressed: pressed)
    }
}

#else

extension Model {
    func setupMacGlobalHotkeys() {}

    func updateMacGlobalHotkeys() {}

    func stopMacGlobalHotkeys() {}
}

#endif
