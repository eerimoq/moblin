import Foundation
@testable import Moblin
import Testing

private let olderVersion = """
{
    "zoom": {"speed": 7, "back": [{"id": "\(UUID())", "name": "2x", "x": 2}]},
    "tapToFocus": true,
    "videoStabilizationMode": "Cinematic",
    "color": {"space": "P3 D65", "lutEnabled": false},
    "mirrorFrontCamera": "Off",
    "alwaysAttachCameraPreview": true,
    "alwaysAttachPhotoShoot": true,
    "cameraControlsEnabled": true,
    "fixedHorizon": true
}
"""

private func decoded(_ json: String) -> SettingsCamera {
    try! JSONDecoder().decode(Database.self, from: json.data(using: .utf8)!).camera
}

@MainActor
struct SettingsCameraSuite {
    @Test
    func olderVersionZoom() {
        let camera = decoded(olderVersion)
        #expect(camera.zoom.speed == 7)
        #expect(camera.zoom.back.map(\.x) == [2])
    }

    @Test
    func olderVersionColor() {
        let camera = decoded(olderVersion)
        #expect(camera.color.space == .p3D65)
        #expect(!camera.color.lutEnabled)
    }

    @Test
    func olderVersionGeneral() {
        let camera = decoded(olderVersion)
        #expect(camera.tapToFocus)
        #expect(camera.videoStabilizationMode == .cinematic)
        #expect(camera.mirrorFrontCamera == .off)
        #expect(camera.alwaysAttachCameraPreview)
        #expect(camera.alwaysAttachPhotoShoot)
        #expect(camera.controlsEnabled)
        #expect(camera.fixedHorizon)
    }

    @Test
    func olderVersionMirrorFrontCameraOnStream() {
        #expect(decoded("""
        {"mirrorFrontCameraOnStream": false}
        """).mirrorFrontCamera == .screenOnly)
    }

    @Test
    func migratedOnce() {
        let camera = decoded("""
        {"camera": {}, "cameraMigrated": true, "tapToFocus": true, "fixedHorizon": true}
        """)
        #expect(!camera.tapToFocus)
        #expect(!camera.fixedHorizon)
    }

    @Test
    func changesAreWrittenForOlderVersions() throws {
        let database = try JSONDecoder().decode(Database.self, from: Data(olderVersion.utf8))
        let camera = database.camera
        camera.zoom.speed = 8
        camera.tapToFocus = false
        camera.videoStabilizationMode = .standard
        camera.color.space = .hlgBt2020
        camera.mirrorFrontCamera = .screenOnly
        camera.alwaysAttachCameraPreview = false
        camera.alwaysAttachPhotoShoot = false
        camera.controlsEnabled = false
        camera.fixedHorizon = false
        var written = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(database)) as? [String: Any]
        )
        written["camera"] = nil
        written["cameraMigrated"] = nil
        let decoded = try JSONDecoder().decode(
            Database.self,
            from: JSONSerialization.data(withJSONObject: written)
        ).camera
        #expect(decoded.zoom.speed == 8)
        #expect(!decoded.tapToFocus)
        #expect(decoded.videoStabilizationMode == .standard)
        #expect(decoded.color.space == .hlgBt2020)
        #expect(decoded.mirrorFrontCamera == .screenOnly)
        #expect(!decoded.alwaysAttachCameraPreview)
        #expect(!decoded.alwaysAttachPhotoShoot)
        #expect(!decoded.controlsEnabled)
        #expect(!decoded.fixedHorizon)
    }

    @Test
    func roundTrip() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: #require(olderVersion.data(using: .utf8))
        )
        let camera = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database)).camera
        #expect(camera.tapToFocus)
        #expect(camera.controlsEnabled)
        #expect(camera.zoom.back.map(\.x) == [2])
    }
}
