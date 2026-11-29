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

func updateMacros(_ macros: SettingsMacros, _ new: [SettingsMacrosMacro]) {
    macros.macros = new.map { newMacro in
        guard let macro = macros.macros.first(where: { $0.id == newMacro.id }) else {
            return newMacro
        }
        macro.name = newMacro.name
        macro.repeatMode = newMacro.repeatMode
        macro.repeatCount = newMacro.repeatCount
        macro.closePanelOnRun = newMacro.closePanelOnRun
        macro.runAtAppStart = newMacro.runAtAppStart
        macro.actions = newMacro.actions.map { newAction in
            guard let action = macro.actions.first(where: { $0.id == newAction.id }) else {
                return newAction
            }
            updateMacroAction(action, newAction)
            return action
        }
        return macro
    }
}

extension Model {
    func remoteControlGetMacros() -> [SettingsMacrosMacro] {
        database.macros.macros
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
