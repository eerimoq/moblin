import Foundation

func updateMacroAction(_ action: SettingsMacrosAction, _ new: SettingsMacrosAction) {
    action.function = new.function
    action.sceneId = new.sceneId
    action.sceneIds = new.sceneIds
    action.autoSceneSwitcherId = new.autoSceneSwitcherId
    action.zoomX = new.zoomX
    action.gimbalPresetId = new.gimbalPresetId
    action.chatMessage = new.chatMessage
    action.notificationMessage = new.notificationMessage
    action.soundId = new.soundId
    action.delay = new.delay
    action.macroId = new.macroId
    action.djiDevices = new.djiDevices
    action.filters = new.filters
    action.record = new.record
    action.mute = new.mute
    action.torch = new.torch
    action.reaction = new.reaction
    action.ifValue = new.ifValue
    action.ifComparison = new.ifComparison
    action.ifOtherValue = new.ifOtherValue
    action.ifRunCount = new.ifRunCount
    action.event = new.event
    action.eventMinimumAmount = new.eventMinimumAmount
    action.eventText = new.eventText
    action.eventSceneId = new.eventSceneId
}

func updateMacro(_ macro: SettingsMacrosMacro, _ new: SettingsMacrosMacro) {
    macro.name = new.name
    macro.repeatMode = new.repeatMode
    macro.repeatCount = new.repeatCount
    macro.closePanelOnRun = new.closePanelOnRun
    macro.runAtAppStart = new.runAtAppStart
    macro.actions = new.actions.map { newAction in
        guard let action = macro.actions.first(where: { $0.id == newAction.id }) else {
            return newAction
        }
        updateMacroAction(action, newAction)
        return action
    }
}

func updateMacros(_ macros: SettingsMacros, _ new: [SettingsMacrosMacro]) {
    macros.macros = new.map { newMacro in
        guard let macro = macros.macros.first(where: { $0.id == newMacro.id }) else {
            return newMacro
        }
        updateMacro(macro, newMacro)
        return macro
    }
}

extension Model {
    func remoteControlGetMacros() -> [SettingsMacrosMacro] {
        database.macros.macros
    }

    func remoteControlCreateMacro(macro: SettingsMacrosMacro) -> Bool {
        let macros = database.macros
        guard !macros.macros.contains(where: { $0.id == macro.id }) else {
            return false
        }
        if macro.name.isEmpty {
            macro.name = makeUniqueName(name: SettingsMacrosMacro.baseName, existingNames: macros.macros)
        }
        guard isValidRemoteControlMacroUpdate(database: database, new: macro, macros: macros.macros + [macro])
        else {
            return false
        }
        macros.macros.append(macro)
        macrosTextFormatChanged()
        remoteControlMacrosStateChanged()
        return true
    }

    func remoteControlUpdateMacro(macro new: SettingsMacrosMacro) -> Bool {
        var macros = database.macros.macros
        guard let index = macros.firstIndex(where: { $0.id == new.id }) else {
            return false
        }
        let macro = macros[index]
        macros[index] = new
        guard isValidRemoteControlMacroUpdate(database: database, new: new, macros: macros) else {
            return false
        }
        updateMacro(macro, new)
        macrosTextFormatChanged()
        remoteControlMacrosStateChanged()
        return true
    }

    func remoteControlDeleteMacro(id: UUID) -> Bool {
        guard let macro = database.macros.macros.first(where: { $0.id == id }) else {
            return false
        }
        stopMacro(macro: macro)
        database.macros.macros.removeAll { $0 === macro }
        remoteControlMacrosStateChanged()
        return true
    }

    func remoteControlSetMacrosOrder(ids: [UUID]) -> Bool {
        let macros = database.macros.macros
        guard isValidRemoteControlMacrosOrder(macros: macros, ids: ids) else {
            return false
        }
        database.macros.macros = ids.compactMap { id in macros.first { $0.id == id } }
        remoteControlMacrosStateChanged()
        return true
    }

    func remoteControlPatchMacro(id: UUID, patch: RemoteControlJsonValue) -> Bool {
        guard let macro = database.macros.macros.first(where: { $0.id == id }),
              let patched = remoteControlPatched(macro, patch),
              patched.id == id
        else {
            return false
        }
        return remoteControlUpdateMacro(macro: patched)
    }

    func remoteControlUpdateMacros(macros new: [SettingsMacrosMacro]) -> Bool {
        guard isValidRemoteControlMacrosUpdate(database: database, new: new) else {
            return false
        }
        let ids = Set(new.map(\.id))
        for macro in database.macros.macros where !ids.contains(macro.id) {
            stopMacro(macro: macro)
        }
        updateMacros(database.macros, new)
        macrosTextFormatChanged()
        remoteControlMacrosStateChanged()
        return true
    }
}
