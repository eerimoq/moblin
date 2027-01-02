import Foundation
@testable import Moblin
import Testing

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func copy(_ camera: SettingsCamera) -> SettingsCamera {
    try! JSONDecoder().decode(SettingsCamera.self, from: JSONEncoder().encode(camera))
}

private func makeCamera() -> SettingsCamera {
    let camera = SettingsCamera()
    camera.zoom.back = [
        SettingsZoomPreset(id: UUID(), name: "1x", x: 1),
        SettingsZoomPreset(id: UUID(), name: "20x", x: 20),
    ]
    camera.zoom.front = [SettingsZoomPreset(id: UUID(), name: "1x", x: 1)]
    camera.color.diskLutsCube = [SettingsColorLut(type: .diskCube, name: "Mine")]
    camera.color.diskLutsPng = [SettingsColorLut(type: .disk, name: "Other")]
    camera.color.lut = camera.color.bundledLuts[0].id
    return camera
}

private let limits = RemoteControlCameraLimits(
    backZoomX: 0.5 ... 10,
    frontZoomX: 1 ... 5,
    colorSpaces: [.srgb, .p3D65],
    videoStabilizationModes: [.off, .standard]
)

private func isValid(limits: RemoteControlCameraLimits = limits, _ edit: (SettingsCamera) -> Void) -> Bool {
    let camera = makeCamera()
    let new = copy(camera)
    edit(new)
    return isValidRemoteControlCameraUpdate(camera: camera, new: new, limits: limits)
}

struct RemoteControlCameraConfigValidationSuite {
    @Test
    func unchangedIsValid() {
        #expect(isValid { _ in })
    }

    @Test
    func togglesAreValid() {
        #expect(isValid {
            $0.tapToFocus = true
            $0.fixedHorizon = true
            $0.controlsEnabled = true
            $0.mirrorFrontCamera = .off
            $0.alwaysAttachCameraPreview = true
            $0.alwaysAttachPhotoShoot = true
        })
    }

    @Test
    func zoomSpeed() {
        #expect(isValid { $0.zoom.speed = 10 })
        #expect(!isValid { $0.zoom.speed = 0.5 })
        #expect(!isValid { $0.zoom.speed = 11 })
    }

    @Test
    func zoomPresetX() {
        #expect(isValid { $0.zoom.back[0].x = 10 })
        #expect(isValid { $0.zoom.front[0].x = 0.5 })
        #expect(!isValid { $0.zoom.back[0].x = 11 })
        #expect(!isValid { $0.zoom.front[0].x = 6 })
        #expect(!isValid { $0.zoom.back[0].x = 0.4 })
    }

    @Test
    func zoomPresetOutOfRangeIsKept() {
        #expect(isValid { $0.zoom.back[0].x = 2 })
    }

    @Test
    func zoomPresetsAreAddedRemovedAndMoved() {
        #expect(isValid { $0.zoom.back.append(SettingsZoomPreset(id: UUID(), name: "", x: 3)) })
        #expect(isValid { $0.zoom.back.removeLast() })
        #expect(isValid { $0.zoom.back.reverse() })
        #expect(!isValid { $0.zoom.back.append(SettingsZoomPreset(id: UUID(), name: "", x: 30)) })
        #expect(!isValid { $0.zoom.front = [] })
        #expect(!isValid { $0.zoom.back.append($0.zoom.back[0]) })
    }

    @Test
    func zoomSwitchTo() {
        #expect(isValid {
            $0.zoom.switchToBack.enabled = true
            $0.zoom.switchToBack.x = 0.5
        })
        #expect(!isValid { $0.zoom.switchToBack.x = 11 })
        #expect(!isValid { $0.zoom.switchToFront.x = 0.5 })
    }

    @Test
    func videoStabilizationMode() {
        #expect(isValid { $0.videoStabilizationMode = .standard })
        #expect(!isValid { $0.videoStabilizationMode = .cinematic })
    }

    @Test
    func colorSpace() {
        #expect(isValid { $0.color.space = .p3D65 })
        #expect(!isValid { $0.color.space = .appleLog })
        var locked = limits
        locked.isColorSpaceLocked = true
        #expect(!isValid(limits: locked) { $0.color.space = .p3D65 })
        #expect(isValid(limits: locked) { $0.color.lutEnabled = false })
    }

    @Test
    func lut() {
        #expect(isValid { $0.color.lut = $0.color.diskLutsCube[0].id })
        #expect(isValid { $0.color.lut = $0.color.bundledLuts[1].id })
        #expect(!isValid { $0.color.lut = UUID() })
        #expect(!isValid {
            $0.color.lut = $0.color.diskLutsPng[0].id
            $0.color.diskLutsPng = []
        })
    }

    @Test
    func diskLutsAreRenamedAndRemovedButNotAdded() {
        #expect(isValid { $0.color.diskLutsCube[0].name = "Renamed" })
        #expect(isValid { $0.color.diskLutsPng = [] })
        #expect(!isValid { $0.color.diskLutsCube.append(SettingsColorLut(type: .diskCube, name: "New")) })
        #expect(!isValid { $0.color.diskLutsPng.append($0.color.diskLutsPng[0]) })
        #expect(!isValid { $0.color.diskLutsPng = $0.color.diskLutsCube })
    }

    @Test
    func patchKeepsWhatItDoesNotName() throws {
        let camera = makeCamera()
        let patched = try #require(try remoteControlPatched(camera, json(#"{"zoom":{"speed":3}}"#)))
        #expect(patched.zoom.speed == 3)
        #expect(patched.zoom.back.map(\.id) == camera.zoom.back.map(\.id))
        #expect(patched.color.lut == camera.color.lut)
        #expect(isValidRemoteControlCameraUpdate(camera: camera, new: patched, limits: limits))
    }

    @Test
    func patchChangesAPresetById() throws {
        let camera = makeCamera()
        let ids = camera.zoom.back.map(\.id)
        let patch = json(#"{"zoom":{"back":[{"id":"\#(ids[0])","x":4},{"id":"\#(ids[1])"}]}}"#)
        let patched = try #require(try remoteControlPatched(camera, patch))
        #expect(patched.zoom.back.map(\.x) == [4, 20])
        #expect(patched.zoom.back.map(\.name) == ["1x", "20x"])
    }

    @Test
    func requestsDecode() throws {
        func decoded(_ text: String) throws -> RemoteControlRequest {
            try JSONDecoder().decode(RemoteControlRequest.self, from: Data(text.utf8))
        }
        guard case .getCamera = try decoded(#"{"getCamera":{}}"#) else {
            Issue.record("Not getCamera")
            return
        }
        guard case let .updateCamera(camera: value) =
            try decoded(#"{"updateCamera":{"camera":{"tapToFocus":true}}}"#)
        else {
            Issue.record("Not updateCamera")
            return
        }
        let camera = try #require(try remoteControlDecoded(SettingsCamera.self, value))
        #expect(camera.tapToFocus)
        #expect(camera.mirrorFrontCamera == .streamAndScreen)
        guard case let .patchCamera(patch: patch) =
            try decoded(#"{"patchCamera":{"patch":{"tapToFocus":true}}}"#)
        else {
            Issue.record("Not patchCamera")
            return
        }
        #expect(patch == json(#"{"tapToFocus":true}"#))
    }
}
