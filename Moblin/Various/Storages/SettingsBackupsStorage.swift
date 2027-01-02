import Foundation

struct SettingsBackup: Identifiable {
    let url: URL
    let date: Date

    var id: URL {
        url
    }
}

private let settingsName = "settings.json"
private let mediaName = "Media"
private let maximumNumberOfBackups = 10

final class SettingsBackupsStorage: Sendable {
    private let directory: URL
    private let mediaRoot: URL

    init(directory: URL = .libraryDirectory.appending(component: "SettingsBackups"),
         mediaRoot: URL = .documentsDirectory)
    {
        self.directory = directory
        self.mediaRoot = mediaRoot
    }

    func list() -> [SettingsBackup] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path())) ?? []
        return names.compactMap { name in
            guard let seconds = Int(name) else {
                return nil
            }
            return SettingsBackup(url: directory.appending(component: name),
                                  date: Date(timeIntervalSince1970: Double(seconds)))
        }
        .sorted { $0.date > $1.date }
    }

    func createIfNeeded(settings: @autoclosure () -> String, now: Date = Date()) {
        let newest = list().first
        if let newest, now.timeIntervalSince(newest.date) <= 24 * 3600 {
            return
        }
        let settings = settings()
        guard let parsedSettings = parse(settings: Data(settings.utf8)) else {
            return
        }
        if let newest,
           let data = try? Data(contentsOf: newest.url.appending(component: settingsName)),
           parse(settings: data) == parsedSettings
        {
            return
        }
        do {
            try create(settings: settings, now: now)
        } catch {
            logger.info("settings-backups: Failed to create with error \(error)")
            return
        }
        for backup in list().dropFirst(maximumNumberOfBackups) {
            delete(backup: backup)
        }
    }

    func delete(backup: SettingsBackup) {
        backup.url.remove()
    }

    @MainActor
    func validSettings(backup: SettingsBackup) throws -> String {
        let settings = try String(
            contentsOf: backup.url.appending(component: settingsName),
            encoding: .utf8
        )
        _ = try Database.fromString(settings: settings)
        return settings
    }

    func restoreMedia(backup: SettingsBackup) throws {
        let staging = directory.appending(component: "restoring")
        staging.remove()
        defer {
            staging.remove()
        }
        try FileManager.default.copyItem(at: backup.url.appending(component: mediaName), to: staging)
        let media = SettingsMediaFiles(root: mediaRoot)
        media.removeFiles()
        media.recreateDirectories()
        for item in SettingsMediaFiles(root: staging).items() {
            let destination = mediaRoot.appending(component: item.lastPathComponent)
            destination.remove()
            try FileManager.default.moveItem(at: item, to: destination)
        }
        _ = createAlertVideosDirectory(root: mediaRoot)
    }

    private func create(settings: String, now: Date) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var excludedDirectory = directory
        try excludedDirectory.setResourceValues(resourceValues)
        let staging = directory.appending(component: "creating")
        staging.remove()
        defer {
            staging.remove()
        }
        let stagingMedia = staging.appending(component: mediaName)
        try FileManager.default.createDirectory(at: stagingMedia, withIntermediateDirectories: true)
        try Data(settings.utf8).write(to: staging.appending(component: settingsName))
        for item in SettingsMediaFiles(root: mediaRoot).items() {
            try FileManager.default.copyItem(
                at: item,
                to: stagingMedia.appending(component: item.lastPathComponent)
            )
        }
        try FileManager.default.moveItem(
            at: staging,
            to: directory.appending(component: String(Int(now.timeIntervalSince1970)))
        )
    }

    private func parse(settings: Data) -> NSDictionary? {
        try? JSONSerialization.jsonObject(with: settings) as? NSDictionary
    }
}
