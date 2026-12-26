import Foundation

private func isValidChange<T: Equatable>(_ old: T, _ new: T, _ isValid: (T) -> Bool) -> Bool {
    old == new || isValid(new)
}

private func isValidReference(_ old: UUID?, _ new: UUID?, _ ids: Set<UUID>) -> Bool {
    isValidChange(old, new) { $0.map { ids.contains($0) } ?? true }
}

private func isValidReferences<T>(_ old: Set<T>, _ new: Set<T>, _ ids: Set<T>) -> Bool {
    new.subtracting(old).isSubset(of: ids)
}

private func isValidActionUpdate(_ action: SettingsMacrosAction,
                                 _ new: SettingsMacrosAction,
                                 _ database: Database,
                                 _ macroIds: Set<UUID>) -> Bool
{
    let sceneIds = Set(database.scenes.map(\.id))
    return isValidChange(action.zoomX, new.zoomX) { $0.isFinite && $0 >= minZoomX }
        && isValidChange(action.delay, new.delay) { (1 ... 60).contains($0) }
        && isValidChange(action.ifRunCount, new.ifRunCount) { (1 ... 10).contains($0) }
        && isValidReference(action.sceneId, new.sceneId, sceneIds)
        && isValidReference(action.eventSceneId, new.eventSceneId, sceneIds)
        && isValidReferences(action.sceneIds, new.sceneIds, sceneIds)
        && isValidReference(action.autoSceneSwitcherId,
                            new.autoSceneSwitcherId,
                            Set(database.autoSceneSwitchers.switchers.map(\.id)))
        && isValidReference(action.gimbalPresetId,
                            new.gimbalPresetId,
                            Set(database.gimbal.presets.map(\.id)))
        && isValidReference(action.soundId,
                            new.soundId,
                            Set(database.alertsMediaGallery.allSounds().map(\.id)))
        && isValidReference(action.macroId, new.macroId, macroIds)
        && isValidReferences(action.djiDevices,
                             new.djiDevices,
                             Set(database.djiDevices.devices.map(\.id)))
        && isValidReferences(action.filters, new.filters, Set(SettingsQuickButtonType.filters()))
}

func isValidRemoteControlMacroUpdate(database: Database,
                                     new: SettingsMacrosMacro,
                                     macros: [SettingsMacrosMacro]) -> Bool
{
    let macro = database.macros.macros.first { $0.id == new.id } ?? SettingsMacrosMacro()
    let macroIds = Set(macros.map(\.id))
    return isValidRemoteControlName(new, macros, database.macros.macros)
        && isValidChange(macro.repeatCount, new.repeatCount) { (1 ... 1_000_000).contains($0) }
        && hasUniqueRemoteControlIds(new.actions)
        && new.actions.allSatisfy { newAction in
            isValidActionUpdate(macro.actions.first { $0.id == newAction.id } ?? SettingsMacrosAction(),
                                newAction,
                                database,
                                macroIds)
        }
}

func isValidRemoteControlMacrosUpdate(database: Database, new: [SettingsMacrosMacro]) -> Bool {
    hasUniqueRemoteControlIds(new)
        && new.allSatisfy { isValidRemoteControlMacroUpdate(database: database, new: $0, macros: new) }
}

func isValidRemoteControlMacrosOrder(macros: [SettingsMacrosMacro], ids: [UUID]) -> Bool {
    ids.count == macros.count && Set(ids) == Set(macros.map(\.id))
}
