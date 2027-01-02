import UIKit
import UniformTypeIdentifiers

extension Model {
    func importSettingsWithConfirmation(action: @escaping () -> Void) {
        pendingSettingsImportAction = action
        presentingSettingsImportConfirmation = true
    }

    func importSettingsFromFile(url: URL, completion: @escaping @MainActor (Bool) -> Void) {
        cleanupBeforeSettingsReplaced()
        settings.importFromFile(url: url) {
            completion($0 == nil)
            self.importDone(message: $0)
        }
    }

    func importSettingsFromData(settings: Data, completion: @escaping @MainActor (Bool) -> Void) {
        let settingsUrl = FileManager.default.temporaryDirectory
            .appendingPathComponent("data_import")
            .appendingPathExtension("moblinSettings")
        try? settings.write(to: settingsUrl)
        importSettingsFromFile(url: settingsUrl) {
            try? FileManager.default.removeItem(at: settingsUrl)
            completion($0)
        }
    }

    func importSettingsFromClipboard(completion: @escaping @MainActor () -> Void) {
        let typeIdentifier = moblinSettingsFileType.identifier
        if let provider = UIPasteboard.general.itemProviders
            .first(where: { $0.hasItemConformingToTypeIdentifier(typeIdentifier) })
        {
            provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier) { settings, _ in
                DispatchQueue.main.async {
                    guard let settings else {
                        self.importFailed(message: String(localized: "No settings found in clipboard"))
                        completion()
                        return
                    }
                    self.importSettingsFromData(settings: settings) { _ in
                        completion()
                    }
                }
            }
        } else if let settings = UIPasteboard.general.string {
            cleanupBeforeSettingsReplaced()
            self.settings.importFromClipboard(settings: settings) {
                completion()
                self.importDone(message: $0)
            }
        } else {
            importFailed(message: String(localized: "No settings found in clipboard"))
            completion()
        }
    }

    func exportToFile(completion: @escaping @MainActor (URL?) -> Void) {
        settings.exportToFile(onCompleted: completion)
    }

    func createSettingsBackupIfNeeded() {
        settingsBackups.createIfNeeded(settings: settings.stored())
    }

    func restoreSettingsBackup(backup: SettingsBackup, completion: @escaping @MainActor () -> Void) {
        cleanupBeforeSettingsReplaced()
        let settings: String
        do {
            settings = try settingsBackups.validSettings(backup: backup)
        } catch {
            completion()
            restoreFailed(message: error.localizedDescription)
            return
        }
        DispatchQueue.global().async { [settingsBackups] in
            let result = Result { try settingsBackups.restoreMedia(backup: backup) }
            DispatchQueue.main.async {
                completion()
                do {
                    try result.get()
                    try self.settings.restore(settings: settings)
                    self.reloadAfterSettingsReplaced()
                    self.makeToast(title: String(localized: "Settings restored"))
                } catch {
                    self.restoreFailed(message: error.localizedDescription)
                }
            }
        }
    }

    func resetSettings() {
        cleanupBeforeSettingsReplaced()
        settings.reset()
        reloadAfterSettingsReplaced()
    }

    private func cleanupBeforeSettingsReplaced() {
        stopAllMacros()
    }

    private func importDone(message: String?) {
        if let message {
            importFailed(message: message)
        } else {
            importSucceeded()
        }
    }

    private func importSucceeded() {
        reloadAfterSettingsReplaced()
        makeToast(title: String(localized: "Settings imported"))
    }

    private func reloadAfterSettingsReplaced() {
        setDebugLogging(on: database.debug.debugLogging)
        setExternalCameraVideoRange()
        setPhotosImageQuality()
        setCurrentStream()
        updateIconImageFromDatabase()
        updateMics()
        updateVideoSources()
        show.chatPhone = isChatPhone()
        updateScreenAutoOff()
        reloadStream()
        lutUpdated()
        chatBotCustomCommandsTextChanged()
        macrosTextFormatChanged()
        resetSelectedScene()
        setupAudioAfterSettingsImport()
        updateQuickButtonPairs()
        loadStealthModeImage()
        loadControlBarBackgroundImage()
        loadFaceBackgroundImage()
        reloadDjiDevicesAfterSettingsImport()
        reloadGoProDevicesAfterSettingsImport()
        reloadHttpProxyServer()
        updateShowTaps()
        updateMacGlobalHotkeys()
    }

    private func importFailed(message: String) {
        makeErrorToast(title: String(localized: "Import settings failed"), subTitle: message)
    }

    private func restoreFailed(message: String) {
        makeErrorToast(title: String(localized: "Restore settings failed"), subTitle: message)
    }
}
