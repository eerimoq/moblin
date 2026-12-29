import Foundation

private func zoomPresetName(x: Float) -> String {
    "\(formatOneDecimal(x))x".replace(".0", "")
}

private func updateZoomPresets(_ presets: inout [SettingsZoomPreset], _ new: [SettingsZoomPreset]) -> Bool {
    var changes = ChangeTracker()
    let newPresets = new.map { newPreset in
        guard let preset = presets.first(where: { $0.id == newPreset.id }) else {
            changes.apply(&newPreset.name, zoomPresetName(x: newPreset.x))
            return newPreset
        }
        if changes.apply(&preset.x, newPreset.x) {
            preset.name = zoomPresetName(x: newPreset.x)
        }
        return preset
    }
    changes.applyItems(&presets, newPresets)
    return changes.changed
}

private func updateZoomSwitchTo(_ switchTo: SettingsZoomSwitchTo, _ new: SettingsZoomSwitchTo) {
    switchTo.enabled = new.enabled
    switchTo.x = new.x
}

extension Model {
    func remoteControlGetCamera() -> SettingsCamera {
        database.camera
    }

    func remoteControlPatchCamera(patch: RemoteControlJsonValue) -> Bool {
        guard let patched = remoteControlPatched(database.camera, patch) else {
            return false
        }
        return remoteControlUpdateCamera(camera: patched)
    }

    func remoteControlUpdateCamera(camera new: SettingsCamera) -> Bool {
        let camera = database.camera
        guard isValidRemoteControlCameraUpdate(camera: camera, new: new, limits: remoteControlCameraLimits())
        else {
            return false
        }
        updateCameraZoom(camera.zoom, new.zoom)
        var changes = ChangeTracker()
        changes.apply(&camera.videoStabilizationMode, new.videoStabilizationMode)
        changes.apply(&camera.mirrorFrontCamera, new.mirrorFrontCamera)
        changes.apply(&camera.alwaysAttachCameraPreview, new.alwaysAttachCameraPreview)
        changes.apply(&camera.alwaysAttachPhotoShoot, new.alwaysAttachPhotoShoot)
        if changes.changed {
            attachCamera()
        }
        if changes.apply(&camera.fixedHorizon, new.fixedHorizon) {
            sceneUpdated()
        }
        if changes.apply(&camera.tapToFocus, new.tapToFocus), !new.tapToFocus {
            setAutoFocus()
        }
        if changes.apply(&camera.controlsEnabled, new.controlsEnabled) {
            setCameraControlsEnabled()
        }
        updateCameraColor(camera.color, new.color)
        return true
    }

    private func remoteControlCameraLimits() -> RemoteControlCameraLimits {
        let (backMinX, backMaxX) = getMinMaxZoomX(position: .back)
        let (frontMinX, frontMaxX) = getMinMaxZoomX(position: .front)
        return RemoteControlCameraLimits(
            backZoomX: backMinX ... max(backMinX, backMaxX),
            frontZoomX: frontMinX ... max(frontMinX, frontMaxX),
            colorSpaces: SettingsColorSpace.allCases.filter {
                switch $0 {
                case .hlgBt2020:
                    supportsHlg
                case .appleLog:
                    supportsAppleLog
                case .appleLog2:
                    supportsAppleLog2
                default:
                    true
                }
            },
            videoStabilizationModes: videoStabilizationModes,
            isColorSpaceLocked: isLive || isRecording
        )
    }

    private func updateCameraZoom(_ zoom: SettingsZoom, _ new: SettingsZoom) {
        zoom.speed = new.speed
        if updateZoomPresets(&zoom.back, new.back) {
            backZoomPresetSettingsUpdated()
        }
        if updateZoomPresets(&zoom.front, new.front) {
            frontZoomPresetSettingUpdated()
        }
        updateZoomSwitchTo(zoom.switchToBack, new.switchToBack)
        updateZoomSwitchTo(zoom.switchToFront, new.switchToFront)
        if zoom.backgroundColor != new.backgroundColor {
            zoom.backgroundColor = new.backgroundColor
            zoom.backgroundColorColor = new.backgroundColor.color()
            self.zoom.objectWillChange.send()
        }
    }

    private func updateCameraColor(_ color: SettingsColor, _ new: SettingsColor) {
        var changes = ChangeTracker()
        if changes.apply(&color.space, new.space) {
            colorSpaceUpdated()
        }
        updateCameraDiskLuts(color.diskLutsCube, new.diskLutsCube, removeLutCube)
        updateCameraDiskLuts(color.diskLutsPng, new.diskLutsPng, removeLutPng)
        if changes.apply(&color.lutEnabled, new.lutEnabled) {
            lutEnabledUpdated()
        }
        if changes.apply(&color.lut, new.lut) {
            lutUpdated()
        }
    }

    private func updateCameraDiskLuts(_ luts: [SettingsColorLut],
                                      _ new: [SettingsColorLut],
                                      _ remove: (IndexSet) -> Void)
    {
        for newLut in new {
            if let lut = luts.first(where: { $0.id == newLut.id }), lut.name != newLut.name {
                setLutName(lut: lut, name: newLut.name)
            }
        }
        let removed = IndexSet(luts.indices.filter { index in !new.contains { $0.id == luts[index].id } })
        if !removed.isEmpty {
            remove(removed)
        }
    }
}
