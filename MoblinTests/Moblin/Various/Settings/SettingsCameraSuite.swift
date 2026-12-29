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

private func keys(_ value: some Encodable) -> Set<String> {
    try! Set((JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as! [String: Any]).keys)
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
    func olderVersionIsNotWritten() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: #require(olderVersion.data(using: .utf8))
        )
        let written = keys(database)
        #expect(written.contains("camera"))
        #expect(written.contains("cameraMigrated"))
        for key in ["zoom", "tapToFocus", "videoStabilizationMode", "color", "mirrorFrontCamera",
                    "alwaysAttachCameraPreview", "alwaysAttachPhotoShoot", "cameraControlsEnabled",
                    "fixedHorizon"]
        {
            #expect(!written.contains(key))
        }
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
