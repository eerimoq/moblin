import Foundation
@testable import Moblin
import Testing

private func decoded(_ json: String) throws -> Database {
    try JSONDecoder().decode(Database.self, from: Data(json.utf8))
}

struct SettingsAudioSuite {
    @Test
    func bluetoothOutputOnlyIsOnByDefault() throws {
        #expect(Database().audio.bluetoothOutputOnly)
        #expect(try decoded("{}").audio.bluetoothOutputOnly)
    }

    @Test
    func bluetoothOutputOnlyMovesFromDebug() throws {
        let json = #"{"debug":{"bluetoothOutputOnly":false},"audio":{"gainDb":3}}"#
        let database = try decoded(json)
        #expect(!database.audio.bluetoothOutputOnly)
        #expect(database.audio.gainDb == 3)
    }

    @Test
    func bluetoothOutputOnlyIsMigratedOnce() throws {
        let database = Database()
        database.audio.bluetoothOutputOnly = false
        let migrated = try decoded(#"{"debug":{"bluetoothOutputOnly":false},"audio":{}}"#)
        migrated.audio.bluetoothOutputOnly = true
        for database in [database, migrated] {
            let stored = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database))
            #expect(stored.audio.bluetoothOutputOnly == database.audio.bluetoothOutputOnly)
        }
    }
}
