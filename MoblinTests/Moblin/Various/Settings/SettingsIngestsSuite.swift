import Foundation
@testable import Moblin
import Testing

private let olderVersion = """
{
    "rtmpServer": {"enabled": true, "port": 1936},
    "srtlaServer": {"enabled": true, "srtPort": 4010},
    "srtClient": {"streams": [{"name": "Srt"}]},
    "ristServer": {"enabled": true, "port": 6501},
    "rtspClient": {"streams": [{"name": "Rtsp"}]},
    "whipServer": {"enabled": true, "port": 7001},
    "whepClient": {"streams": [{"name": "Whep"}]},
    "mobcamClient": {"streams": [{"name": "Mobcam"}]},
    "ingestsSoftwareVideoDecoding": true
}
"""

private func decoded(_ json: String) throws -> Database {
    try JSONDecoder().decode(Database.self, from: Data(json.utf8))
}

private func written(_ database: Database) throws -> [String: Any] {
    try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(database)) as? [String: Any])
}

private func expectOlderVersion(_ ingests: SettingsIngests) {
    #expect(ingests.rtmpServer.enabled)
    #expect(ingests.rtmpServer.port == 1936)
    #expect(ingests.srtlaServer.enabled)
    #expect(ingests.srtlaServer.srtPort == 4010)
    #expect(ingests.srtClient.streams.map(\.name) == ["Srt"])
    #expect(ingests.ristServer.enabled)
    #expect(ingests.ristServer.port == 6501)
    #expect(ingests.rtspClient.streams.map(\.name) == ["Rtsp"])
    #expect(ingests.whipServer.enabled)
    #expect(ingests.whipServer.port == 7001)
    #expect(ingests.whepClient.streams.map(\.name) == ["Whep"])
    #expect(ingests.mobcamClient.streams.map(\.name) == ["Mobcam"])
    #expect(ingests.softwareVideoDecoding)
}

@MainActor
struct SettingsIngestsSuite {
    @Test
    func olderVersionIsMigrated() throws {
        try expectOlderVersion(decoded(olderVersion).ingests)
    }

    @Test
    func roundTrip() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: JSONEncoder().encode(decoded(olderVersion))
        )
        expectOlderVersion(database.ingests)
    }

    @Test
    func migratedOnce() throws {
        let ingests = try decoded("""
        {"ingests": {}, "ingestsMigrated": true, "rtmpServer": {"enabled": true}}
        """).ingests
        #expect(!ingests.rtmpServer.enabled)
        #expect(ingests.mobcamClient.streams.isEmpty)
    }

    @Test
    func changesAreWrittenForOlderVersions() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: JSONEncoder().encode(decoded(olderVersion))
        )
        database.ingests.rtmpServer.port = 1937
        database.ingests.srtlaServer.srtPort = 4011
        database.ingests.srtClient.streams[0].name = "Srt 2"
        database.ingests.ristServer.port = 6502
        database.ingests.rtspClient.streams[0].name = "Rtsp 2"
        database.ingests.whipServer.port = 7002
        database.ingests.whepClient.streams[0].name = "Whep 2"
        database.ingests.mobcamClient.streams[0].name = "Mobcam 2"
        database.ingests.softwareVideoDecoding = false
        var written = try written(database)
        written["ingests"] = nil
        written["ingestsMigrated"] = nil
        let ingests = try JSONDecoder().decode(
            Database.self,
            from: JSONSerialization.data(withJSONObject: written)
        ).ingests
        #expect(ingests.rtmpServer.port == 1937)
        #expect(ingests.srtlaServer.srtPort == 4011)
        #expect(ingests.srtClient.streams.map(\.name) == ["Srt 2"])
        #expect(ingests.ristServer.port == 6502)
        #expect(ingests.rtspClient.streams.map(\.name) == ["Rtsp 2"])
        #expect(ingests.whipServer.port == 7002)
        #expect(ingests.whepClient.streams.map(\.name) == ["Whep 2"])
        #expect(ingests.mobcamClient.streams.map(\.name) == ["Mobcam 2"])
        #expect(!ingests.softwareVideoDecoding)
    }

    @Test
    func gameControllersAreWrittenForOlderVersions() throws {
        let written = try written(Database())
        #expect((written["gameControllers"] as? [[String: Any]])?.count == 1)
    }

    @Test
    func olderVersionGameControllersAreKept() throws {
        let id = UUID()
        let database = try decoded("""
        {"gameControllers": [{
            "id": "\(id)",
            "buttons": [{"name": "a.circle", "text": "A", "function": "Mute"}]
        }]}
        """)
        let again = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database))
        for controllers in [database.gameControllers.controllers, again.gameControllers.controllers] {
            #expect(controllers.map(\.id) == [id])
            #expect(controllers.first?.buttons.map(\.name) == ["a.circle"])
            #expect(controllers.first?.buttons.map(\.function) == [.mute])
        }
    }

    @Test
    func removedGameControllersStayRemoved() throws {
        let database = try decoded(#"{"gameControllers": []}"#)
        #expect(database.gameControllers.controllers.isEmpty)
        let again = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database))
        #expect(again.gameControllers.controllers.isEmpty)
    }

    @Test
    func missingGameControllersGetOne() throws {
        #expect(try decoded("{}").gameControllers.controllers.count == 1)
    }
}
