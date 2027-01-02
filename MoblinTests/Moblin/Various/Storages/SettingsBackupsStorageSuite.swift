import Foundation
@testable import Moblin
import Testing

private let day = 24.0 * 3600
private let start = Date(timeIntervalSince1970: 1_800_000_000)

private struct Fixture: ~Copyable {
    let temporary: TemporaryDirectory
    let mediaRoot: URL
    let storage: SettingsBackupsStorage

    init() throws {
        temporary = try TemporaryDirectory()
        mediaRoot = createAndGetDirectory(root: temporary.url, name: "Documents")
        storage = SettingsBackupsStorage(
            directory: temporary.url.appending(component: "Backups"),
            mediaRoot: mediaRoot
        )
    }

    func image() -> URL {
        createAndGetDirectory(root: mediaRoot, name: imagesStorageDirectory).appending(component: "image")
    }
}

struct SettingsBackupsStorageSuite {
    @Test
    func firstBackupIsCreated() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: #"{"a": 1}"#, now: start)
        #expect(fixture.storage.list().map(\.date) == [start])
    }

    @Test(arguments: [(day, 1), (day + 1, 2)])
    func changedSettingsAreBackedUpOnceADay(elapsed: Double, count: Int) throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: #"{"a": 1}"#, now: start)
        fixture.storage.createIfNeeded(settings: #"{"a": 2}"#, now: start + elapsed)
        #expect(fixture.storage.list().count == count)
    }

    @Test
    func unchangedSettingsInAnotherKeyOrderAreNotBackedUp() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: #"{"a": 1, "b": {"c": 2, "d": 3}}"#, now: start)
        fixture.storage.createIfNeeded(settings: #"{"b": {"d": 3, "c": 2}, "a": 1}"#, now: start + 2 * day)
        #expect(fixture.storage.list().count == 1)
    }

    @Test(arguments: ["", "{", "[]"])
    func invalidSettingsAreNotBackedUp(settings: String) throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: settings, now: start)
        #expect(fixture.storage.list().isEmpty)
    }

    @Test
    func onlyTheLatestTenAreKept() throws {
        let fixture = try Fixture()
        for index in 0 ..< 12 {
            fixture.storage.createIfNeeded(
                settings: #"{"a": \#(index)}"#,
                now: start + Double(index) * 2 * day
            )
        }
        #expect(fixture.storage.list().map(\.date) == (2 ..< 12).reversed().map {
            start + Double($0) * 2 * day
        })
    }

    @Test
    func deletedBackupIsNotListed() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        try fixture.storage.delete(backup: #require(fixture.storage.list().first))
        #expect(fixture.storage.list().isEmpty)
    }

    @Test
    func mediaIsRestoredAfterTheOriginalIsDeleted() throws {
        let fixture = try Fixture()
        try Data("old".utf8).write(to: fixture.image())
        let stealthModeImage = fixture.mediaRoot.appending(component: stealthModeImagePath.lastPathComponent)
        try Data("stealth".utf8).write(to: stealthModeImage)
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        fixture.image().remove()
        stealthModeImage.remove()
        let backup = try #require(fixture.storage.list().first)
        try fixture.storage.restoreMedia(backup: backup)
        #expect(try Data(contentsOf: fixture.image()) == Data("old".utf8))
        #expect(try Data(contentsOf: stealthModeImage) == Data("stealth".utf8))
    }

    @Test
    func mediaAddedAfterTheBackupIsRemovedByRestore() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        try Data("new".utf8).write(to: fixture.image())
        let backup = try #require(fixture.storage.list().first)
        try fixture.storage.restoreMedia(backup: backup)
        #expect(!fixture.image().exists())
    }

    @Test
    func backupCanBeRestoredTwice() throws {
        let fixture = try Fixture()
        try Data("old".utf8).write(to: fixture.image())
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        let backup = try #require(fixture.storage.list().first)
        try fixture.storage.restoreMedia(backup: backup)
        try Data("new".utf8).write(to: fixture.image())
        try fixture.storage.restoreMedia(backup: backup)
        #expect(try Data(contentsOf: fixture.image()) == Data("old".utf8))
    }

    @Test
    func backupWithoutMediaLeavesCurrentMedia() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        try Data("new".utf8).write(to: fixture.image())
        let backup = try #require(fixture.storage.list().first)
        backup.url.appending(component: "Media").remove()
        #expect(throws: (any Error).self) {
            try fixture.storage.restoreMedia(backup: backup)
        }
        #expect(fixture.image().exists())
    }

    @Test
    @MainActor
    func settingsAreReadBack() throws {
        let fixture = try Fixture()
        let settings = try Database().toString()
        fixture.storage.createIfNeeded(settings: settings, now: start)
        let backup = try #require(fixture.storage.list().first)
        #expect(try fixture.storage.validSettings(backup: backup) == settings)
    }

    @Test
    @MainActor
    func brokenSettingsAreRejected() throws {
        let fixture = try Fixture()
        fixture.storage.createIfNeeded(settings: "{}", now: start)
        let backup = try #require(fixture.storage.list().first)
        try Data("{".utf8).write(to: backup.url.appending(component: "settings.json"))
        #expect(throws: (any Error).self) {
            try fixture.storage.validSettings(backup: backup)
        }
    }
}
